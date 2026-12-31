# DragFront

**Lleva un archivo de Finder a otra app en un solo arrastre.** Mantenlo un instante sobre el ícono de una app abierta en el Dock. Cuando su ventana pase al frente, mueve el archivo hasta el lugar donde quieras soltarlo.

[**Descargar DragFront 0.2 para Mac**](https://github.com/leduay/DragFront/releases/download/v0.2/DragFront-0.2-macOS.zip) · [Versiones y suma SHA-256](https://github.com/leduay/DragFront/releases/latest) · [English](English.md)

[![Pruebas en macOS](https://github.com/leduay/DragFront/actions/workflows/macOS.yml/badge.svg?branch=main)](https://github.com/leduay/DragFront/actions/workflows/macOS.yml)

## Instalación

Compilación universal para macOS 13 o posterior, Apple Silicon e Intel. Interfaz en español. El arrastre de Finder a Chrome se probó en Apple Silicon. Falta probarlo en Intel y en las versiones anteriores de macOS.

1. Descomprime el ZIP, mueve **DragFront.app** a **Aplicaciones** y ábrela.
2. La descarga tiene firma local *ad hoc* y carece de notarización de Apple. Si macOS no puede verificar el desarrollador, comprueba el origen y consulta la [guía de Apple](https://support.apple.com/es-es/102445). También puedes compilar la app desde el código.
3. En la ventana de DragFront, pulsa **Permiso de Accesibilidad…**. Autoriza la app en **Ajustes del Sistema → Privacidad y seguridad**. Según tu versión, busca Accesibilidad o Control de dispositivos y acceso a datos.
4. Marca **Activar arrastre rápido desde el Dock**. En la barra de menús verás **DF** cuando esté activo y **DF ⏸** cuando esté en pausa.

## Prueba rápida

Abre un borrador de correo que acepte archivos adjuntos. Vuelve a Finder y arrastra un archivo sobre el ícono del correo en el Dock. Mantén el botón pulsado. En cuanto veas el borrador, mueve el archivo sobre el mensaje y suéltalo. También puedes usar la [prueba local](Examples/) incluida en el código fuente. Abre el HTML en Chrome y arrastra el TXT al recuadro pasando por el Dock.

- En **DF → Espera** elige 80, 120, 180, 300 o 500 ms. La espera inicial es de 180 ms.
- **DF → Iniciar al entrar en mi sesión** es opcional. Si macOS solicita autorización, confírmala en los ajustes de inicio de sesión.
- Si se activa otra ventana de la misma app, trae primero al frente la que quieras usar. DragFront busca la ventana enfocada, la principal o la primera accesible. Solo funciona con apps abiertas y el destino debe aceptar el archivo. El resultado puede variar al cambiar de escritorio.
- Tras actualizar, si el permiso deja de funcionar, elimina la entrada de DragFront de Accesibilidad y vuelve a agregar la copia de Aplicaciones.

## Permisos y privacidad

Accesibilidad permite controlar otras aplicaciones. DragFront usa ese acceso para identificar el ícono bajo el puntero y traer la ventana al frente. Observa eventos del botón izquierdo y consulta el estado de Escape durante el arrastre. El temporizador de 25 ms se detiene al soltar el botón.

La app comprueba los tipos de datos y el contador de cambios del arrastre. No lee el nombre, la ruta ni el contenido del archivo arrastrado. No modifica el portapapeles general, no transmite datos por red y solo guarda preferencias locales.

Para desinstalarla, desactiva el inicio automático, elige **DF → Salir**, revoca el permiso y mueve la app a la papelera.

## Compilar y probar

Con las herramientas de línea de comandos de Xcode instaladas, ejecuta en la raíz del repositorio:

```sh
./build.sh
```

El script ejecuta las [pruebas de lógica](Source/LogicTests.swift), compila ambas arquitecturas y verifica la firma local de `build/DragFront.app`. Las pruebas cubren detección, cancelación, cambio de destino y tiempo de espera. La activación de ventanas se prueba manualmente.

Para [informar de un problema](https://github.com/leduay/DragFront/issues), indica la versión de macOS, el procesador, las apps de origen y destino y los pasos para reproducirlo. Evita incluir archivos o datos privados.

## Licencia de uso

Puedes descargar, compilar y usar DragFront gratis. La [licencia](LICENSE) no concede permiso de redistribución. Para compartir la app, envía el enlace a este repositorio.
