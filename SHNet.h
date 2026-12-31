#pragma once
#include <stdint.h>
#include <sys/types.h>
#include <sys/socket.h>

void sh_net_install(void);                                  // تركيب الاعتراض مرة واحدة
void sh_net_set(const char *relay_ip, int enabled);
void sh_net_stats(unsigned *sent, unsigned *received);

ssize_t sh_sendto(int, const void *, size_t, int, const struct sockaddr *, socklen_t);
ssize_t sh_recvfrom(int, void *, size_t, int, struct sockaddr *, socklen_t *);
ssize_t sh_recv(int, void *, size_t, int);
int sh_close(int);
