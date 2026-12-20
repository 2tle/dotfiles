{ pkgs, bongocatPackage }:

pkgs.writeScript "bongocat-follow-focus" ''
  #!${pkgs.python3}/bin/python3
  import json
  import os
  from pathlib import Path
  import select
  import signal
  import socket
  import subprocess
  import struct
  import sys
  import time

  BONGOCAT = "${bongocatPackage}/bin/bongocat"
  CONFIG = os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "bongocat-follow-focus.conf")
  last_config = None
  last_output = None
  child = None

  def hypr_socket(name):
      runtime = os.environ.get("XDG_RUNTIME_DIR")
      sig = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE")
      if not runtime or not sig:
          raise RuntimeError("Hyprland runtime variables are missing")
      return os.path.join(runtime, "hypr", sig, name)

  def hypr_json(command):
      with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as sock:
          sock.connect(hypr_socket(".socket.sock"))
          sock.sendall(("j/" + command).encode())
          chunks = []
          while True:
              chunk = sock.recv(65536)
              if not chunk:
                  break
              chunks.append(chunk)
      return json.loads(b"".join(chunks).decode() or "null")

  def pick_target():
      window = hypr_json("activewindow") or {}
      monitors = hypr_json("monitors") or []
      if not monitors:
          return "", 0, 0

      focused = next((m for m in monitors if m.get("focused")), monitors[0])
      monitor = next((m for m in monitors if m["id"] == window.get("monitor")), focused)
      # Hyprland window coordinates and Bongo Cat offsets use logical pixels.
      axis = "height" if monitor.get("transform", 0) % 2 else "width"
      width = monitor[axis] / monitor.get("scale", 1)
      x_offset = 0
      if window.get("mapped", True) and window.get("at") and window.get("size"):
          center_x = window["at"][0] + window["size"][0] / 2
          # Keep both paws clear of the app menus and status icons.
          travel = max(0, width / 2 - 480)
          x_offset = round(max(-travel, min(travel, center_x - monitor["x"] - width / 2)))
      return monitor.get("name", ""), width, x_offset

  def keyboard_devices(sysfs="/sys/class/input", dev_root="/dev/input"):
      # Linux key codes below BTN_MISC (0x100) are keys, not mouse/gamepad
      # buttons. Inspect capabilities, never the device's brand or name.
      # sysfs prints unsigned-long words, most significant word first.
      word_bits = struct.calcsize("L") * 8
      devices = []
      for event in sorted(Path(sysfs).glob("event*")):
          try:
              words = (event / "device/capabilities/key").read_text().split()
              bits = 0
              for word in words:
                  bits = (bits << word_bits) | int(word, 16)
              if bits & ((1 << 256) - 2):
                  devices.append(f"{dev_root}/{event.name}")
          except (OSError, ValueError):
              # A device may disappear during enumeration.
              continue
      return devices

  def render_config():
      monitor, width, x_offset = pick_target()
      devices = keyboard_devices()
      device_config = "\n".join(f"keyboard_device={device}" for device in devices)
      # Suppress upstream's fallback to a fixed event node when unplugged.
      if not devices:
          device_config = "keyboard_device=/dev/input/bongocat-no-keyboards"
      text = f"""# Auto-generated. Follow the focused Hyprland window.
  cat_x_offset={x_offset}
  cat_y_offset=0
  cat_height=48
  cat_align=center
  mirror_x=0
  mirror_y=0
  enable_antialiasing=1
  overlay_position=top
  overlay_height=36
  overlay_opacity=0
  layer=overlay
  idle_frame=0
  keypress_duration=150
  test_animation_duration=200
  test_animation_interval=0
  fps=60
  enable_hand_mapping=1
  idle_sleep_timeout=0
  enable_scheduled_sleep=0
  sleep_begin=22:00
  sleep_end=06:00
  enable_debug=0
  monitor={monitor}
  {device_config}
  hotplug_scan_interval=1
  """
      # An idle overlay may keep its last frame at the old screen center after a resize.
      output = (monitor, width) if monitor else None
      return output, text

  def stop_child():
      global child
      if child is None:
          return
      # --watch-config forks a worker; stop the whole process group so an
      # output-disconnected worker cannot survive a restart and spin.
      try:
          os.killpg(child.pid, signal.SIGTERM)
          child.wait(timeout=2)
      except ProcessLookupError:
          pass
      except subprocess.TimeoutExpired:
          os.killpg(child.pid, signal.SIGKILL)
          child.wait()
      child = None

  def write_config_and_maybe_restart(force_restart=False):
      global last_config, last_output, child
      try:
          output, text = render_config()
      except Exception as exc:
          print(f"bongocat-follow-focus: {exc}", file=sys.stderr)
          return
      if text != last_config:
          tmp = CONFIG + ".tmp"
          with open(tmp, "w") as f:
              f.write(text)
          os.replace(tmp, CONFIG)
          last_config = text
      if force_restart or child is None or child.poll() is not None or output != last_output:
          stop_child()
          if output:
              child = subprocess.Popen([BONGOCAT, "--watch-config", "--config", CONFIG], start_new_session=True)
          last_output = output

  def shutdown(signum, frame):
      stop_child()
      raise SystemExit(0)

  signal.signal(signal.SIGTERM, shutdown)
  signal.signal(signal.SIGINT, shutdown)
  write_config_and_maybe_restart()

  while True:
      try:
          with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as events:
              events.connect(hypr_socket(".socket2.sock"))
              buf = b""
              next_device_scan = time.monotonic() + 1
              while True:
                  # Check hotplug with both quiet and busy Hyprland sockets.
                  if time.monotonic() >= next_device_scan:
                      write_config_and_maybe_restart()
                      next_device_scan = time.monotonic() + 1
                  if not select.select([events], [], [], max(0, next_device_scan - time.monotonic()))[0]:
                      continue
                  chunk = events.recv(4096)
                  if not chunk:
                      break
                  buf += chunk
                  while b"\n" in buf:
                      line, buf = buf.split(b"\n", 1)
                      if line.startswith((b"monitoradded>>", b"monitorremoved>>", b"monitoraddedv2>>", b"monitorremovedv2>>")):
                          write_config_and_maybe_restart(force_restart=True)
                      elif line.startswith((b"activewindow>>", b"movewindow>>", b"resizewindow>>", b"focusedmon>>", b"monitorfocused>>", b"workspace>>")):
                          write_config_and_maybe_restart()
      except Exception as exc:
          print(f"bongocat-follow-focus: reconnecting after {exc}", file=sys.stderr)
          time.sleep(1)
          write_config_and_maybe_restart(force_restart=True)
''
