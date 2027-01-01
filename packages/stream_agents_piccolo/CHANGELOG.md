## Upcoming

- Added the package: voice calls over PiccoloRTC for Android and iOS apps, with the voice session, controller, views and camera that `stream_agents_voice` has.
  - An app with both packages calls over PiccoloRTC on Android and iOS, and over WebRTC everywhere else.
  - `streamAgentsPiccoloRegister` in `register.dart` has the calls made after it go over PiccoloRTC.
  - Joining a call asks for the microphone, also when it is joined muted, and fails when it is not allowed.
  - A call that loses its connection keeps joining again, however long the device is offline, until the call is over or the agent has left.
