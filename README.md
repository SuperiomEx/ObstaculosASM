# Juego de Obstáculos en Assembly

Este es un proyecto de juego desarrollado en Assembly x86 para modo real (16-bit).

## Descripción

Juego simple de obstáculos donde el jugador debe esquivar objetos mientras avanza. El juego incluye:
- Control del jugador mediante teclado
- Sistema de colisiones
- Contador de tiempo
- Gráficos en modo VGA

## Archivos

- `CasiFInal.ASM` - Código fuente principal del juego
- `CasiFInal.img` - Imagen de disco booteable compilada

## Cómo ejecutar

Este programa está diseñado para ejecutarse en un emulador x86 como QEMU o VirtualBox:

```bash
qemu-system-i386 -drive file=CasiFInal.img,format=raw
```

## Desarrollo

Desarrollado como proyecto académico para la asignatura de Assembly.

### Universidad
2do Año - 2do Semestre
