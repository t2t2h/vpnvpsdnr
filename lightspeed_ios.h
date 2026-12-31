#pragma once
#include <stddef.h>
#include <stdint.h>
// منفذة في lib.rs — بروتوكول LightSpeed v3 (رأس 24 بايت)
int lightspeed_start(const char *relay_ip);   // 0 = الريلاي رد، -1 = إعداد خاطئ، -3 = لا رد
int lightspeed_stop(void);
int lightspeed_current_latency_ms(void);      // RTT وقت التشغيل، -1 = لا يوجد
int lightspeed_wrap(const uint8_t dst_ip[4], uint16_t dst_port,
                    const uint8_t *data, size_t len, uint8_t *out, size_t cap); // الطول أو -1
int lightspeed_unwrap(const uint8_t *pkt, size_t len);  // بداية البيانات أو -1
