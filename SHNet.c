// اعتراض UDP: يغلف حزم التطبيق ويمررها عبر الريلاي، ويفك الردود ويعيد عنوان السيرفر الأصلي.
// يعمل داخل صورة التويك نفسها، لذلك استدعاءاته لـ sendto/recvfrom هنا هي الأصلية.
#include "SHNet.h"
#include "lightspeed_ios.h"
#include <arpa/inet.h>
#include <errno.h>
#include <netinet/in.h>
#include <pthread.h>
#include <string.h>
#include <unistd.h>

#define MAX_FD    1024
#define MAX_DATA  1348   // 1400 - IP - UDP - رأس النفق
#define RELAY_PORT 4434
#define DEAD_AFTER 50    // أرسلنا هذا العدد بدون أي رد: نرجع للاتصال المباشر

// الريلاي يقبل وجهة واحدة لكل منفذ مصدر، فنثبت أول وجهة لكل socket
static struct slot { uint32_t ip; uint16_t port; unsigned sent, recv; int used; } slots[MAX_FD];
static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
static uint32_t relayIP;
static int enabled;
static unsigned totalSent, totalRecv;

void sh_net_set(const char *ip, int on) {
    pthread_mutex_lock(&lock);
    struct in_addr a;
    enabled = on && ip && inet_pton(AF_INET, ip, &a) == 1;
    if (enabled) relayIP = a.s_addr;
    pthread_mutex_unlock(&lock);
}

void sh_net_stats(unsigned *s, unsigned *r) { *s = totalSent; *r = totalRecv; }

// يستخرج IPv4 من عنوان AF_INET أو IPv4-mapped داخل AF_INET6
static int get4(const struct sockaddr *sa, uint32_t *ip, uint16_t *port) {
    if (sa->sa_family == AF_INET) {
        const struct sockaddr_in *a = (const void *)sa;
        *ip = a->sin_addr.s_addr; *port = ntohs(a->sin_port); return 1;
    }
    if (sa->sa_family == AF_INET6) {
        const struct sockaddr_in6 *a = (const void *)sa;
        if (!IN6_IS_ADDR_V4MAPPED(&a->sin6_addr)) return 0;
        memcpy(ip, &a->sin6_addr.s6_addr[12], 4); *port = ntohs(a->sin6_port); return 1;
    }
    return 0;
}

static void set4(struct sockaddr_storage *sa, uint32_t ip, uint16_t port) {
    if (sa->ss_family == AF_INET) {
        struct sockaddr_in *a = (void *)sa;
        a->sin_addr.s_addr = ip; a->sin_port = htons(port);
    } else {
        struct sockaddr_in6 *a = (void *)sa;
        memcpy(&a->sin6_addr.s6_addr[12], &ip, 4); a->sin6_port = htons(port);
    }
}

static int is_public(uint32_t net) {
    uint32_t h = ntohl(net);
    unsigned a = h >> 24, b = (h >> 16) & 255;
    return !(a == 0 || a == 10 || a == 127 || a >= 224 || (a == 172 && b >= 16 && b < 32) ||
             (a == 192 && b == 168) || (a == 169 && b == 254) || (a == 100 && b >= 64 && b < 128));
}

ssize_t sh_sendto(int fd, const void *buf, size_t len, int flags,
                  const struct sockaddr *to, socklen_t tolen) {
    uint32_t ip; uint16_t port; int type = 0; socklen_t tl = sizeof type;
    int saved = errno, tunnel = 0;
    if (enabled && fd >= 0 && fd < MAX_FD && to && buf && len <= MAX_DATA && get4(to, &ip, &port) &&
        is_public(ip) && port != 53 && port != 123 &&
        getsockopt(fd, SOL_SOCKET, SO_TYPE, &type, &tl) == 0 && type == SOCK_DGRAM) {
        pthread_mutex_lock(&lock);
        struct slot *s = &slots[fd];
        if (ip != relayIP) {
            if (!s->used) { s->used = 1; s->ip = ip; s->port = port; s->sent = s->recv = 0; }
            tunnel = s->ip == ip && s->port == port && !(s->sent >= DEAD_AFTER && !s->recv);
            if (tunnel) { s->sent++; totalSent++; }
        }
        pthread_mutex_unlock(&lock);
    }
    errno = saved;
    if (!tunnel) return sendto(fd, buf, len, flags, to, tolen);

    uint8_t pkt[MAX_DATA + 24];
    int n = lightspeed_wrap((const uint8_t *)&ip, port, buf, len, pkt, sizeof pkt);
    if (n < 0) return sendto(fd, buf, len, flags, to, tolen);
    struct sockaddr_storage relay;
    memset(&relay, 0, sizeof relay);
    memcpy(&relay, to, tolen < sizeof relay ? tolen : sizeof relay);
    set4(&relay, relayIP, RELAY_PORT);
    ssize_t r = sendto(fd, pkt, (size_t)n, flags, (struct sockaddr *)&relay, tolen);
    return r == n ? (ssize_t)len : r;
}

ssize_t sh_recvfrom(int fd, void *buf, size_t len, int flags,
                    struct sockaddr *from, socklen_t *fromlen) {
    if (fd < 0 || fd >= MAX_FD || !slots[fd].used)
        return recvfrom(fd, buf, len, flags, from, fromlen);

    for (;;) {
        uint8_t pkt[2048];
        struct sockaddr_storage src;
        socklen_t sl = sizeof src;
        ssize_t n = recvfrom(fd, pkt, sizeof pkt, flags, (struct sockaddr *)&src, &sl);
        if (n < 0) return n;

        uint32_t ip; uint16_t port; int off = 0;
        if (get4((struct sockaddr *)&src, &ip, &port) && ip == relayIP && port == RELAY_PORT) {
            off = lightspeed_unwrap(pkt, (size_t)n);
            if (off < 0) {  // ليست بيانات: نتخلص منها ونقرأ التالية
                if (flags & MSG_PEEK) recv(fd, pkt, sizeof pkt, flags & ~MSG_PEEK);
                continue;
            }
            pthread_mutex_lock(&lock);
            set4(&src, slots[fd].ip, slots[fd].port);
            if (!(flags & MSG_PEEK)) { slots[fd].recv++; totalRecv++; }
            pthread_mutex_unlock(&lock);
        }
        size_t data = (size_t)(n - off), copy = data < len ? data : len;
        memcpy(buf, pkt + off, copy);
        if (from && fromlen) {
            memcpy(from, &src, *fromlen < sl ? *fromlen : sl);
            *fromlen = sl;
        }
        return (ssize_t)copy;
    }
}

ssize_t sh_recv(int fd, void *buf, size_t len, int flags) {
    if (fd < 0 || fd >= MAX_FD || !slots[fd].used) return recv(fd, buf, len, flags);
    return sh_recvfrom(fd, buf, len, flags, NULL, NULL);
}

int sh_close(int fd) {
    if (fd >= 0 && fd < MAX_FD) {
        pthread_mutex_lock(&lock);
        slots[fd].used = 0;
        pthread_mutex_unlock(&lock);
    }
    return close(fd);
}
