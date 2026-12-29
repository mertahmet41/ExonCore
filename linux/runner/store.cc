#include "store.h"

#include <webkit2/webkit2.h>
#include <string>

namespace {
struct Request {
  FlMethodCall* call;
  GtkWidget* box;
  WebKitWebView* web;
  std::string page;
  std::string delivery;
  guint timeout;
};

gboolean close_request(gpointer data) {
  auto* r = static_cast<Request*>(data);
  r->timeout = 0;
  gtk_widget_destroy(r->box);
  return G_SOURCE_REMOVE;
}

void finish(GtkWidget*, gpointer data) {
  auto* r = static_cast<Request*>(data);
  if (r->timeout) g_source_remove(r->timeout);
  g_signal_handlers_disconnect_by_data(r->web, r);
  g_autoptr(FlValue) result = r->delivery.empty()
      ? fl_value_new_null() : fl_value_new_string(r->delivery.c_str());
  fl_method_call_respond_success(r->call, result, nullptr);
  g_object_unref(r->call);
  delete r;
}

gboolean policy(WebKitWebView*, WebKitPolicyDecision* decision,
                WebKitPolicyDecisionType type, gpointer data) {
  if (type == WEBKIT_POLICY_DECISION_TYPE_RESPONSE) return FALSE;
  if (type == WEBKIT_POLICY_DECISION_TYPE_NEW_WINDOW_ACTION) {
    webkit_policy_decision_ignore(decision);
    return TRUE;
  }
  auto* r = static_cast<Request*>(data);
  auto* action = webkit_navigation_policy_decision_get_navigation_action(
      WEBKIT_NAVIGATION_POLICY_DECISION(decision));
  const char* url = webkit_uri_request_get_uri(webkit_navigation_action_get_request(action));
  if (url && g_str_has_prefix(url, "https://")) {
    // The Dart download queue validates the host and path again before fetching.
    if (!g_strstr_len(url, -1, "?attach=") && !g_strstr_len(url, -1, "&attach="))
      return FALSE;
    if (r->delivery.empty()) {
      r->delivery = url;
      g_source_remove(r->timeout);
      r->timeout = g_idle_add(close_request, r);
    }
  } else if (g_strcmp0(url, "about:blank") == 0) {
    return FALSE;
  }
  webkit_policy_decision_ignore(decision);
  return TRUE;
}

void loaded(WebKitWebView* web, WebKitLoadEvent event, gpointer data) {
  auto* r = static_cast<Request*>(data);
  if (event != WEBKIT_LOAD_FINISHED ||
      g_strcmp0(webkit_web_view_get_uri(web), r->page.c_str()) != 0) return;
  webkit_web_view_evaluate_javascript(web,
      "document.querySelector('button[data-media-id]')?.click();",
      -1, nullptr, nullptr, nullptr, nullptr, nullptr);
}

void request(FlMethodChannel*, FlMethodCall* call, gpointer overlay) {
  auto* args = fl_method_call_get_args(call);
  if (g_strcmp0(fl_method_call_get_name(call), "request") ||
      fl_value_get_type(args) != FL_VALUE_TYPE_STRING ||
      !g_str_has_prefix(fl_value_get_string(args), "https://www.romsgames.net/")) {
    fl_method_call_respond_not_implemented(call, nullptr);
    return;
  }
  auto* box = gtk_box_new(GTK_ORIENTATION_VERTICAL, 6);
  gtk_widget_set_halign(box, GTK_ALIGN_CENTER);
  gtk_widget_set_valign(box, GTK_ALIGN_CENTER);
  auto* close = gtk_button_new_with_label("İndirme hazırlanıyor • İptal");
  gtk_box_pack_start(GTK_BOX(box), close, FALSE, FALSE, 0);
  g_signal_connect_swapped(close, "clicked", G_CALLBACK(gtk_widget_destroy), box);
  auto* web = WEBKIT_WEB_VIEW(webkit_web_view_new());
  auto* style = webkit_user_style_sheet_new(
      "html,body{background:#14171b!important}body{visibility:hidden!important}"
      "body .grecaptcha-badge,body #recaptcha,body iframe[src*='/recaptcha/']{visibility:visible!important}",
      WEBKIT_USER_CONTENT_INJECT_TOP_FRAME, WEBKIT_USER_STYLE_LEVEL_USER, nullptr, nullptr);
  webkit_user_content_manager_add_style_sheet(webkit_web_view_get_user_content_manager(web), style);
  webkit_user_style_sheet_unref(style);
  gtk_widget_set_size_request(GTK_WIDGET(web), 480, 480);
  gtk_box_pack_start(GTK_BOX(box), GTK_WIDGET(web), TRUE, TRUE, 0);
  auto* r = new Request{FL_METHOD_CALL(g_object_ref(call)), box, web,
                       fl_value_get_string(args), {}, 0};
  r->timeout = g_timeout_add_seconds(120, close_request, r);
  g_signal_connect(box, "destroy", G_CALLBACK(finish), r);
  g_signal_connect(web, "decide-policy", G_CALLBACK(policy), r);
  g_signal_connect(web, "load-changed", G_CALLBACK(loaded), r);
  gtk_overlay_add_overlay(GTK_OVERLAY(overlay), box);
  gtk_widget_show_all(box);
  webkit_web_view_load_uri(web, r->page.c_str());
}
}  // namespace

void register_store(FlView* view, GtkOverlay* overlay) {
  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  g_autoptr(FlMethodChannel) channel = fl_method_channel_new(
      fl_engine_get_binary_messenger(fl_view_get_engine(view)), "exoncore/store",
      FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(channel, request, overlay, nullptr);
}
