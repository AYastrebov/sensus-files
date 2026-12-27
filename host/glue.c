/* SPDX-License-Identifier: MIT
 * Between the kit's tile.cpp and the Rust side (src/lib.rs), which does all that touches files: texts go both ways. */
#include "tile.h"
void app_start(const wchar_t *own, int n);
void app_poll(void);
void app_end(void);

void on_start(void)
{
  wchar_t own[300];
  wsprintfW(own, L"%sdata\\files", tile_base());
  app_start(own, (int)ihu_wcslen(own));
}
void on_beat(void) { app_poll(); }
void on_end(void) { app_end(); }
/* On Qt's thread only */
void host_reply(const wchar_t *s, int n) { tile_set_text("reply", s, n); }
