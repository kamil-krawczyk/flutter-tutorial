#include "kanal_akcentu.h"

#include <cmath>
#include <cstring>

// GTK 3 nie ma osobnego koloru akcentu. Najbliżej jest kolor zaznaczenia
// z motywu, którym aplikacje GTK wyróżniają zaznaczony tekst i pozycje.
static constexpr char kKolor[] = "theme_selected_bg_color";

// Stan kanału; żyje do końca działania programu, jak okno.
struct KanalAkcentu {
  GtkWidget* widok;        // widok Fluttera: z jego stylu czytamy kolor
  FlEventChannel* zmiany;  // strumień pulpit/akcent/zmiany
  gulong sygnal;           // podłączenie "style-updated" albo 0
  int64_t ostatni;         // ostatnio wysłany akcent
};

// Akcent jako liczba 0xAARRGGBB albo -1, gdy motyw go nie podaje.
static int64_t akcent(GtkWidget* widok) {
  GdkRGBA kolor;
  GtkStyleContext* styl = gtk_widget_get_style_context(widok);
  if (!gtk_style_context_lookup_color(styl, kKolor, &kolor)) {
    return -1;
  }
  int64_t argb = 0;
  const double skladowe[] = {kolor.alpha, kolor.red, kolor.green, kolor.blue};
  for (double skladowa : skladowe) {
    argb = argb << 8 | std::lround(skladowa * 255);
  }
  return argb;
}

// Wartość dla Darta: int albo null.
static FlValue* wartosc(int64_t argb) {
  return argb < 0 ? fl_value_new_null() : fl_value_new_int(argb);
}

// Wywołanie metody z Darta (kanał pulpit/akcent).
static void wywolanie_cb(FlMethodChannel* kanal,
                         FlMethodCall* wywolanie,
                         gpointer dane) {
  auto* self = static_cast<KanalAkcentu*>(dane);
  g_autoptr(GError) blad = nullptr;
  if (strcmp(fl_method_call_get_name(wywolanie), "pobierz") == 0) {
    g_autoptr(FlValue) wynik = wartosc(akcent(self->widok));
    fl_method_call_respond_success(wywolanie, wynik, &blad);
  } else {
    // W Darcie MissingPluginException.
    fl_method_call_respond_not_implemented(wywolanie, &blad);
  }
  if (blad != nullptr) {
    g_warning("pulpit/akcent: %s", blad->message);
  }
}

// Zmienił się styl widoku (np. motyw GTK): wyślij akcent, jeśli jest inny.
static void styl_cb(GtkWidget* widok, gpointer dane) {
  auto* self = static_cast<KanalAkcentu*>(dane);
  int64_t teraz = akcent(widok);
  if (teraz == self->ostatni) {
    return;
  }
  self->ostatni = teraz;
  g_autoptr(FlValue) zdarzenie = wartosc(teraz);
  fl_event_channel_send(self->zmiany, zdarzenie, nullptr, nullptr);
}

// Dart zaczął słuchać strumienia.
static FlMethodErrorResponse* sluchaj_cb(FlEventChannel* kanal,
                                         FlValue* argumenty,
                                         gpointer dane) {
  auto* self = static_cast<KanalAkcentu*>(dane);
  self->ostatni = akcent(self->widok);
  self->sygnal = g_signal_connect(self->widok, "style-updated",
                                  G_CALLBACK(styl_cb), self);
  return nullptr;
}

// Dart przestał słuchać.
static FlMethodErrorResponse* anuluj_cb(FlEventChannel* kanal,
                                        FlValue* argumenty,
                                        gpointer dane) {
  auto* self = static_cast<KanalAkcentu*>(dane);
  g_clear_signal_handler(&self->sygnal, self->widok);
  return nullptr;
}

void kanal_akcentu_register_with_registrar(FlPluginRegistrar* registrar) {
  FlBinaryMessenger* messenger = fl_plugin_registrar_get_messenger(registrar);
  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  auto* self = new KanalAkcentu{
      GTK_WIDGET(fl_plugin_registrar_get_view(registrar)), nullptr, 0, -1};

  // Kanał trzyma komunikator (messenger), więc nie musimy go zapamiętywać.
  g_autoptr(FlMethodChannel) kanal =
      fl_method_channel_new(messenger, "pulpit/akcent", FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(kanal, wywolanie_cb, self, nullptr);

  self->zmiany = fl_event_channel_new(messenger, "pulpit/akcent/zmiany",
                                      FL_METHOD_CODEC(codec));
  fl_event_channel_set_stream_handlers(self->zmiany, sluchaj_cb, anuluj_cb,
                                       self, nullptr);
}
