# Playt

A lightweight video player for Linux that also opens images. Built with Qt Quick and libmpv.

![Playt looping two seconds of a video, with yellow brackets marking the range on the timeline](docs/screenshot.png)

- **Loop is built in.** Press `L` to loop the video. Drag the yellow brackets on the timeline to loop just a part.
- **Scrolling moves through the video.** One tick is a hundredth of its length, and it never touches the volume. On images, it zooms.
- **The picture comes first.** The window wraps the video, and the controls leave when you stop moving.

## Keys

| Video | |
|---|---|
| `Space` or click | Play or pause |
| `L` | Loop on or off |
| `I` / `O` | Start / end the loop here |
| `X` | Loop the whole video again |
| Scroll up / down | Forward / back by 1% |
| `←` / `→` | Back / forward 5 seconds |
| `,` / `.` | Previous / next frame |
| `↑` / `↓`, `M` | Volume, mute |

| Image | |
|---|---|
| Scroll, pinch, `+` / `-` | Zoom |
| Drag, two fingers | Pan |
| `0` / `1` | Fit / actual size |

| Everywhere | |
|---|---|
| `F` or double-click | Full screen |
| `Ctrl+O`, or drop a file | Open |
| `Q` | Quit |

## Install

Download `Playt.flatpak` from the [latest release](https://github.com/IcyFeVA/playt/releases/latest), then:

    flatpak install --user Playt.flatpak

It includes everything needed to play common formats, on any distribution with Flatpak.

## Build the Flatpak

    flatpak install --user flathub org.flatpak.Builder
    flatpak run org.flatpak.Builder --user --install --install-deps-from=flathub --force-clean \
      --state-dir=build/flatpak-state --repo=build/flatpak-repo build/flatpak packaging/io.github.icyfeva.Playt.yml
    flatpak run io.github.icyfeva.Playt

To share it as a single file:

    flatpak build-bundle build/flatpak-repo build/Playt.flatpak io.github.icyfeva.Playt stable \
      --runtime-repo=https://dl.flathub.org/repo/flathub.flatpakrepo

## Build

On Fedora:

    sudo dnf install cmake ninja-build gcc-c++ qt6-qtbase-devel qt6-qtdeclarative-devel qt6-qtsvg-devel mpv-devel
    cmake -B build -G Ninja && cmake --build build
    ./build/playt video.mp4

Extra formats: `kf6-kimageformats` adds AVIF, HEIC, JPEG XL and others. H.264 and HEVC need the FFmpeg from RPM Fusion.

Install for your user, including the app menu entry:

    cmake --install build --prefix ~/.local

## Test

    ctest --test-dir build -j3 --output-on-failure

The tests drive the real app in an invisible Wayland session. They need `ffmpeg` and `kwin_wayland`.

## License

GPL-3.0-or-later. The bundled Hanken Grotesk font is under the SIL Open Font License.
