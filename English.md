# DragFront for macOS

Drag a file over a running app’s Dock icon. When the window comes forward, keep holding the mouse button, move into the window and drop the file. The default delay is 180 ms. The app’s interface is in Spanish.

[Download DragFront 0.2](https://github.com/leduay/DragFront/releases/download/v0.2/DragFront-0.2-macOS.zip) · [Release notes and checksum](https://github.com/leduay/DragFront/releases/latest) · [Español](README.md)

## Setup

1. Unzip the download, move DragFront to Applications and open it. The universal build targets macOS 13 or later on Apple silicon and Intel. Manual testing has been limited to Apple silicon on a recent macOS version.
2. This build is signed ad hoc and has not been notarized by Apple. If macOS cannot verify the developer, check the download source and review [Apple’s guidance](https://support.apple.com/en-us/102445). To build locally, install the Xcode Command Line Tools and run `./build.sh` from the project root. The script runs logic tests and produces `build/DragFront.app`.
3. Choose **Permiso de Accesibilidad…** and grant Accessibility access in System Settings. This is a powerful permission. DragFront uses it to identify Dock icons and raise windows.
4. Check **Activar arrastre rápido desde el Dock**. The menu bar shows **DF** when active and **DF ⏸** when paused. Use **Espera** to change the delay or **Iniciar al entrar en mi sesión** to launch at login.

Only running apps with accessible windows are supported. If several windows are open, DragFront prefers the focused or main window. The destination must support dropping the file.

DragFront observes left mouse events and checks Escape during a drag. It inspects drag types and the change count without reading the dragged file’s path, name or contents. It makes no network requests. To uninstall, disable launch at login, choose **Salir**, revoke Accessibility access and move the app to the Trash.

The [license](LICENSE) allows free download, compilation and use. It does not grant redistribution rights. Share the official project link.
