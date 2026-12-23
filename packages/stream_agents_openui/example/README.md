# OpenUI gallery

A gallery of OpenUI programs, shown by `stream_agents_openui`'s `OpenUIRenderer` in light and dark: six programs of
an OpenUI example gallery, from information cards to a form, a table and every chart, and the Ohrid trip example the
Stream agent backend gives its model.

The Ohrid example places the app's own `PlaceCard`, which the gallery adds to the host as an app component. Its other
components, `TripMap` and `CalendarCheck`, aren't the app's, so the example says which components are unknown.

"Replay" writes a program one line at a time, so components come in as an agent streams them.

Below each program, the app lists what a person's actions did: each action an agent would get, with its label and
payload, each link that would open, and each problem the renderer reports.

```bash
flutter run
```
