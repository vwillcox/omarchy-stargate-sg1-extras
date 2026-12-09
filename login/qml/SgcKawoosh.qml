import QtQuick
import QtMultimedia

// The kawoosh, played over the gate room (SgcScene.qml) once chevron seven
// locks: the theme's loop from that moment until the event horizon settles.
// Its own file, loaded by a Loader, so a system without Qt Multimedia only
// loses the clip, not the screen.
//
// The clip is paused on its first frame as soon as it loads, so play() starts
// at once (from cold it took half a second or more). A moment before its end
// a still of that moment takes over (a video output goes black once its clip
// has played, paused or not), and `finished` comes then, on an error, or
// after the clip's length plus a margin whatever the player does: the lock or
// login never waits on it.
Item {
  id: root

  property url source
  // The still of the settled event horizon (gate-open.webp).
  property url holdSource
  property int durationMs: 0
  property bool play: false
  property bool done: false
  signal finished()

  function finish() {
    if (done) return
    done = true
    finished()
  }

  onPlayChanged: {
    if (play) {
      done = false
      player.play()
      deadline.restart()
    } else {
      deadline.stop()
      player.pause()
      player.position = 0
    }
  }

  MediaPlayer {
    id: player
    source: root.source
    videoOutput: output
    onErrorOccurred: (error, errorString) => {
      console.warn("sgc kawoosh:", errorString)
      if (root.play) root.finish()
    }
    onMediaStatusChanged: {
      if (mediaStatus === MediaPlayer.LoadedMedia && !root.play) pause()
      if (mediaStatus === MediaPlayer.EndOfMedia && root.play) root.finish()
    }
    onPositionChanged: {
      if (root.play && !root.done && player.position >= root.durationMs - 140) {
        pause()
        root.finish()
      }
    }
  }

  // Nothing shows until the clip plays; it starts on the frame the lit
  // chevrons already show, so the change can't be seen.
  VideoOutput {
    id: output
    anchors.fill: parent
    fillMode: VideoOutput.Stretch
    visible: root.play && !root.done
  }

  // Decoded while the clip waits, so taking over costs nothing.
  Image {
    anchors.fill: parent
    source: root.holdSource
    asynchronous: true
    cache: true
    visible: root.play && root.done && status === Image.Ready
  }

  Timer {
    id: deadline
    interval: root.durationMs + 900
    onTriggered: root.finish()
  }
}
