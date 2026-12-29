#include "my_application.h"
#include <glib-unix.h>

static gboolean terminate_app(gpointer data) {
  g_application_quit(G_APPLICATION(data));
  return G_SOURCE_REMOVE;
}

int main(int argc, char** argv) {
  // GTK owns the event loop. SDL is used only for audio and controller polling.
  g_setenv("SDL_NO_SIGNAL_HANDLERS", "1", FALSE);
  g_autoptr(MyApplication) app = my_application_new();
  g_unix_signal_add(SIGTERM, terminate_app, app);
  return g_application_run(G_APPLICATION(app), argc, argv);
}
