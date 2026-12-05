#include "my_application.h"

#include <flutter_linux/flutter_linux.h>
#ifdef GDK_WINDOWING_X11
#include <gdk/gdkx.h>
#endif

#include <cstring>

#include "flutter/generated_plugin_registrant.h"

struct _MyApplication {
  GtkApplication parent_instance;
  char** dart_entrypoint_arguments;
  GtkWindow* window;
  GtkHeaderBar* header_bar;
  GtkLabel* subtitle_label;
  GtkCssProvider* css_provider;
  FlView* view;
  FlMethodChannel* window_channel;
};

G_DEFINE_TYPE(MyApplication, my_application, GTK_TYPE_APPLICATION)

static GdkPixbuf* load_app_icon_pixbuf() {
  g_autoptr(GPtrArray) candidates = g_ptr_array_new_with_free_func(g_free);

  g_autofree gchar* exe_path = g_file_read_link("/proc/self/exe", nullptr);
  if (exe_path != nullptr) {
    g_autofree gchar* exe_dir = g_path_get_dirname(exe_path);
    g_ptr_array_add(candidates, g_build_filename(exe_dir, "data", "icons",
                                                 "mars_icon.png", nullptr));
    g_ptr_array_add(candidates,
                    g_build_filename(exe_dir, "..", "..", "..", "..", "assets",
                                     "icons", "mars_icon.png", nullptr));
    g_ptr_array_add(candidates,
                    g_build_filename(exe_dir, "..", "..", "..", "assets",
                                     "icons", "mars_icon.png", nullptr));
  }
  g_ptr_array_add(candidates, g_strdup("assets/icons/mars_icon.png"));

  for (guint i = 0; i < candidates->len; ++i) {
    const gchar* path =
        static_cast<const gchar*>(g_ptr_array_index(candidates, i));
    if (g_file_test(path, G_FILE_TEST_EXISTS)) {
      g_autoptr(GError) error = nullptr;
      GdkPixbuf* pixbuf = gdk_pixbuf_new_from_file(path, &error);
      if (pixbuf != nullptr) {
        return pixbuf;
      }
    }
  }
  return nullptr;
}

static void apply_window_theme(MyApplication* self, gboolean is_dark) {
  if (self->view != nullptr) {
    GdkRGBA bg;
    gdk_rgba_parse(&bg, is_dark ? "#1E222D" : "#E6EBF2");
    fl_view_set_background_color(self->view, &bg);
  }

  if (self->css_provider == nullptr) {
    return;
  }

  const gchar* light_css =
      "headerbar.mars-headerbar {\n"
      "  background-color: #E6EBF2;\n"
      "  background-image: none;\n"
      "  border-bottom: 1px solid #CFD8E6;\n"
      "  box-shadow: none;\n"
      "  min-height: 44px;\n"
      "  padding: 0 10px;\n"
      "}\n"
      "headerbar.mars-headerbar .mars-title {\n"
      "  color: #1A2233;\n"
      "  font-weight: 700;\n"
      "  font-size: 13px;\n"
      "}\n"
      "headerbar.mars-headerbar .mars-dot {\n"
      "  color: #FF5A1F;\n"
      "  font-weight: 800;\n"
      "  font-size: 12px;\n"
      "}\n"
      "headerbar.mars-headerbar .mars-subtitle {\n"
      "  color: #5A657A;\n"
      "  font-weight: 500;\n"
      "  font-size: 12px;\n"
      "}\n"
      "headerbar.mars-headerbar button.titlebutton {\n"
      "  min-width: 28px;\n"
      "  min-height: 28px;\n"
      "  padding: 0;\n"
      "  margin: 0 2px;\n"
      "  border-radius: 8px;\n"
      "  border: none;\n"
      "  background-color: transparent;\n"
      "  background-image: none;\n"
      "  box-shadow: none;\n"
      "  color: #5A657A;\n"
      "}\n"
      "headerbar.mars-headerbar button.titlebutton:hover {\n"
      "  background-color: #D5DFEE;\n"
      "  color: #1A2233;\n"
      "}\n"
      "headerbar.mars-headerbar button.titlebutton.close:hover {\n"
      "  background-color: #E11D48;\n"
      "  color: #FFFFFF;\n"
      "}\n";

  const gchar* dark_css =
      "headerbar.mars-headerbar {\n"
      "  background-color: #1E222D;\n"
      "  background-image: none;\n"
      "  border-bottom: 1px solid #2B3242;\n"
      "  box-shadow: none;\n"
      "  min-height: 44px;\n"
      "  padding: 0 10px;\n"
      "}\n"
      "headerbar.mars-headerbar .mars-title {\n"
      "  color: #EEF1F7;\n"
      "  font-weight: 700;\n"
      "  font-size: 13px;\n"
      "}\n"
      "headerbar.mars-headerbar .mars-dot {\n"
      "  color: #FF5A1F;\n"
      "  font-weight: 800;\n"
      "  font-size: 12px;\n"
      "}\n"
      "headerbar.mars-headerbar .mars-subtitle {\n"
      "  color: #9BA4B8;\n"
      "  font-weight: 500;\n"
      "  font-size: 12px;\n"
      "}\n"
      "headerbar.mars-headerbar button.titlebutton {\n"
      "  min-width: 28px;\n"
      "  min-height: 28px;\n"
      "  padding: 0;\n"
      "  margin: 0 2px;\n"
      "  border-radius: 8px;\n"
      "  border: none;\n"
      "  background-color: transparent;\n"
      "  background-image: none;\n"
      "  box-shadow: none;\n"
      "  color: #9BA4B8;\n"
      "}\n"
      "headerbar.mars-headerbar button.titlebutton:hover {\n"
      "  background-color: #2A3142;\n"
      "  color: #EEF1F7;\n"
      "}\n"
      "headerbar.mars-headerbar button.titlebutton.close:hover {\n"
      "  background-color: #E11D48;\n"
      "  color: #FFFFFF;\n"
      "}\n";

  g_autoptr(GError) error = nullptr;
  if (!gtk_css_provider_load_from_data(
          self->css_provider, is_dark ? dark_css : light_css, -1, &error)) {
    g_warning("Failed to load Mars headerbar CSS: %s",
              error != nullptr ? error->message : "unknown error");
  }
}

static void window_method_call_cb(FlMethodChannel* channel,
                                  FlMethodCall* method_call,
                                  gpointer user_data) {
  MyApplication* self = MY_APPLICATION(user_data);
  const gchar* method = fl_method_call_get_name(method_call);
  FlValue* args = fl_method_call_get_args(method_call);
  g_autoptr(FlMethodResponse) response = nullptr;

  if (std::strcmp(method, "setTheme") == 0) {
    gboolean is_dark = FALSE;
    if (args != nullptr && fl_value_get_type(args) == FL_VALUE_TYPE_MAP) {
      FlValue* dark_val = fl_value_lookup_string(args, "dark");
      if (dark_val != nullptr &&
          fl_value_get_type(dark_val) == FL_VALUE_TYPE_BOOL) {
        is_dark = fl_value_get_bool(dark_val);
      }
    }
    apply_window_theme(self, is_dark);
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
  } else if (std::strcmp(method, "setWindowMeta") == 0) {
    if (args != nullptr && fl_value_get_type(args) == FL_VALUE_TYPE_MAP) {
      FlValue* title_val = fl_value_lookup_string(args, "title");
      if (title_val != nullptr &&
          fl_value_get_type(title_val) == FL_VALUE_TYPE_STRING &&
          self->window != nullptr) {
        const gchar* title = fl_value_get_string(title_val);
        if (title != nullptr && title[0] != '\0') {
          gtk_window_set_title(self->window, title);
        }
      }

      FlValue* subtitle_val = fl_value_lookup_string(args, "subtitle");
      if (subtitle_val != nullptr &&
          fl_value_get_type(subtitle_val) == FL_VALUE_TYPE_STRING &&
          self->subtitle_label != nullptr) {
        const gchar* subtitle = fl_value_get_string(subtitle_val);
        gtk_label_set_text(
            self->subtitle_label,
            (subtitle != nullptr && subtitle[0] != '\0') ? subtitle
                                                         : "API Client");
      }
    }
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
  } else {
    response = FL_METHOD_RESPONSE(fl_method_not_implemented_response_new());
  }

  g_autoptr(GError) error = nullptr;
  if (!fl_method_call_respond(method_call, response, &error)) {
    g_warning("Failed to send response on mars/window: %s", error->message);
  }
}

// Called when first Flutter frame received.
static void first_frame_cb(MyApplication* self, FlView* view) {
  gtk_widget_show(gtk_widget_get_toplevel(GTK_WIDGET(view)));
}

// Implements GApplication::activate.
static void my_application_activate(GApplication* application) {
  MyApplication* self = MY_APPLICATION(application);
  GtkWindow* window =
      GTK_WINDOW(gtk_application_window_new(GTK_APPLICATION(application)));
  self->window = window;

  gtk_window_set_title(window, "Mars — API Client");
  gtk_window_set_role(window, "Mars");
  gtk_window_set_default_icon_name(APPLICATION_ID);

  g_autoptr(GdkPixbuf) icon_pixbuf = load_app_icon_pixbuf();
  if (icon_pixbuf != nullptr) {
    gtk_window_set_icon(window, icon_pixbuf);
    gtk_window_set_default_icon(icon_pixbuf);
  } else {
    gtk_window_set_icon_name(window, APPLICATION_ID);
  }

  if (self->css_provider == nullptr) {
    self->css_provider = gtk_css_provider_new();
    GdkScreen* css_screen = gtk_window_get_screen(window);
    if (css_screen != nullptr) {
      gtk_style_context_add_provider_for_screen(
          css_screen, GTK_STYLE_PROVIDER(self->css_provider),
          GTK_STYLE_PROVIDER_PRIORITY_USER);
    }
  }

  // Use a header bar when running in GNOME or Wayland.
  // If running on X and not using GNOME then fall back to a traditional title
  // bar for compatibility with tiling window managers.
  gboolean use_header_bar = TRUE;
#ifdef GDK_WINDOWING_X11
  GdkScreen* screen = gtk_window_get_screen(window);
  if (GDK_IS_X11_SCREEN(screen)) {
    const gchar* wm_name = gdk_x11_screen_get_window_manager_name(screen);
    if (g_strcmp0(wm_name, "GNOME Shell") != 0) {
      use_header_bar = FALSE;
    }
  }
#endif
  if (use_header_bar) {
    GtkHeaderBar* header_bar = GTK_HEADER_BAR(gtk_header_bar_new());
    self->header_bar = header_bar;
    gtk_style_context_add_class(
        gtk_widget_get_style_context(GTK_WIDGET(header_bar)), "mars-headerbar");
    gtk_header_bar_set_show_close_button(header_bar, TRUE);
    gtk_header_bar_set_decoration_layout(header_bar,
                                         ":minimize,maximize,close");

    GtkWidget* brand_box = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 8);
    gtk_widget_set_margin_start(brand_box, 4);

    if (icon_pixbuf != nullptr) {
      g_autoptr(GdkPixbuf) scaled_icon = gdk_pixbuf_scale_simple(
          icon_pixbuf, 20, 20, GDK_INTERP_BILINEAR);
      if (scaled_icon != nullptr) {
        GtkWidget* icon_image = gtk_image_new_from_pixbuf(scaled_icon);
        gtk_box_pack_start(GTK_BOX(brand_box), icon_image, FALSE, FALSE, 0);
      }
    }

    GtkWidget* title_label = gtk_label_new("Mars");
    gtk_style_context_add_class(gtk_widget_get_style_context(title_label),
                                "mars-title");
    gtk_box_pack_start(GTK_BOX(brand_box), title_label, FALSE, FALSE, 0);

    GtkWidget* dot_label = gtk_label_new("•");
    gtk_style_context_add_class(gtk_widget_get_style_context(dot_label),
                                "mars-dot");
    gtk_box_pack_start(GTK_BOX(brand_box), dot_label, FALSE, FALSE, 0);

    GtkWidget* subtitle_label = gtk_label_new("API Client");
    self->subtitle_label = GTK_LABEL(subtitle_label);
    gtk_style_context_add_class(gtk_widget_get_style_context(subtitle_label),
                                "mars-subtitle");
    gtk_label_set_ellipsize(self->subtitle_label, PANGO_ELLIPSIZE_END);
    gtk_label_set_max_width_chars(self->subtitle_label, 42);
    gtk_box_pack_start(GTK_BOX(brand_box), subtitle_label, FALSE, FALSE, 0);

    gtk_header_bar_pack_start(header_bar, brand_box);

    // Keep the center area empty so dragging the headerbar stays clean.
    GtkWidget* empty_center = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 0);
    gtk_widget_show(empty_center);
    gtk_header_bar_set_custom_title(header_bar, empty_center);

    gtk_widget_show_all(GTK_WIDGET(header_bar));
    gtk_window_set_titlebar(window, GTK_WIDGET(header_bar));
  }

  gtk_window_set_default_size(window, 1320, 820);
  gtk_widget_set_size_request(GTK_WIDGET(window), 920, 560);

  g_autoptr(FlDartProject) project = fl_dart_project_new();
  fl_dart_project_set_dart_entrypoint_arguments(
      project, self->dart_entrypoint_arguments);

  FlView* view = fl_view_new(project);
  self->view = view;
  apply_window_theme(self, FALSE);
  gtk_widget_show(GTK_WIDGET(view));
  gtk_container_add(GTK_CONTAINER(window), GTK_WIDGET(view));

  // Show the window when Flutter renders.
  // Requires the view to be realized so we can start rendering.
  g_signal_connect_swapped(view, "first-frame", G_CALLBACK(first_frame_cb),
                           self);
  gtk_widget_realize(GTK_WIDGET(view));

  fl_register_plugins(FL_PLUGIN_REGISTRY(view));

  FlBinaryMessenger* messenger =
      fl_engine_get_binary_messenger(fl_view_get_engine(view));
  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  self->window_channel =
      fl_method_channel_new(messenger, "mars/window", FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(self->window_channel,
                                            window_method_call_cb, self,
                                            nullptr);

  gtk_widget_grab_focus(GTK_WIDGET(view));
}

// Implements GApplication::local_command_line.
static gboolean my_application_local_command_line(GApplication* application,
                                                  gchar*** arguments,
                                                  int* exit_status) {
  MyApplication* self = MY_APPLICATION(application);
  // Strip out the first argument as it is the binary name.
  self->dart_entrypoint_arguments = g_strdupv(*arguments + 1);

  g_autoptr(GError) error = nullptr;
  if (!g_application_register(application, nullptr, &error)) {
    g_warning("Failed to register: %s", error->message);
    *exit_status = 1;
    return TRUE;
  }

  g_application_activate(application);
  *exit_status = 0;

  return TRUE;
}

// Implements GApplication::startup.
static void my_application_startup(GApplication* application) {
  // Perform any actions required at application startup.
  G_APPLICATION_CLASS(my_application_parent_class)->startup(application);
}

// Implements GApplication::shutdown.
static void my_application_shutdown(GApplication* application) {
  // Perform any actions required at application shutdown.
  G_APPLICATION_CLASS(my_application_parent_class)->shutdown(application);
}

// Implements GObject::dispose.
static void my_application_dispose(GObject* object) {
  MyApplication* self = MY_APPLICATION(object);
  if (self->window_channel != nullptr) {
    fl_method_channel_set_method_call_handler(self->window_channel, nullptr,
                                              nullptr, nullptr);
  }
  g_clear_object(&self->window_channel);
  g_clear_object(&self->css_provider);
  self->window = nullptr;
  self->header_bar = nullptr;
  self->subtitle_label = nullptr;
  self->view = nullptr;
  g_clear_pointer(&self->dart_entrypoint_arguments, g_strfreev);
  G_OBJECT_CLASS(my_application_parent_class)->dispose(object);
}

static void my_application_class_init(MyApplicationClass* klass) {
  G_APPLICATION_CLASS(klass)->activate = my_application_activate;
  G_APPLICATION_CLASS(klass)->local_command_line =
      my_application_local_command_line;
  G_APPLICATION_CLASS(klass)->startup = my_application_startup;
  G_APPLICATION_CLASS(klass)->shutdown = my_application_shutdown;
  G_OBJECT_CLASS(klass)->dispose = my_application_dispose;
}

static void my_application_init(MyApplication* self) {}

MyApplication* my_application_new() {
  // Set the program name to the application ID, which helps various systems
  // like GTK and desktop environments map this running application to its
  // corresponding .desktop file. This ensures better integration by allowing
  // the application to be recognized beyond its binary name.
  g_set_prgname(APPLICATION_ID);
  g_set_application_name("Mars");

  return MY_APPLICATION(g_object_new(my_application_get_type(),
                                     "application-id", APPLICATION_ID, "flags",
                                     G_APPLICATION_NON_UNIQUE, nullptr));
}
