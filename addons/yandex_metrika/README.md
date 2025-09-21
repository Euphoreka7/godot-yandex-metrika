# Yandex Metrika Plugin for Godot 4.x

A plugin that enables Yandex Metrika tracking in Godot games. This plugin supports both page views and custom events.

## Setup

1. Enable the plugin in your Godot project:

   - Copy the `addons/yandex_metrika` folder to your project
   - Go to Project → Project Settings → Plugins
   - Enable the "Yandex Metrika" plugin

2. Configure your Google Analytics credentials:
   - Go to Project → Project Settings → General
   - In the top right enable "Advanced Settings" with the toggle
   - Scroll down to "ga4" section
   - Fill in the following settings:
     - `tid`: Your TID (format: "1234567890")
     - `ms`: Your MS (format: "xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx")
     - `session_lifetime`: Configurable session lifetime between page view and custom event
     - `root_url`: Used in page view event. "https://foo.bar" format
     - `referer`: Used in page view event as a referrer source
     - `not_verbose_print`: Enable logging in not verbose stdout

## Usage

### Tracking Page Views

```gdscript
# This will use provided title and root_url from settings as dl
YandexMetrika.track_page_view("Home page")

# This will use provided title and root_url + path (https://foo.bar/about) as dl
YandexMetrika.track_page_view("About page", '/about')
```

### Tracking Custom Events

By default YandexMetrika sends "prefetch" page view event before sending custom event. Without pageview custom events will be accepted but will not be tracked
If user session is new or expired - prefetch will be triggered to renew user session automatically

```gdscript
YandexMetrika.track_event("game_launch", {
   "game_version": "1.0.0",
   "param": "value",
   "other_param": "other_value"
}) # dr will be set to _referer

YandexMetrika.track_event(
   "custom_event",
   {
      "param_1": "1",
      "param_2": "2"
   },
   '/custom_path'
) # dr in event params will be set to _referer + provided custom_path
```

## License

MIT License - Feel free to use in any project, commercial or otherwise.
