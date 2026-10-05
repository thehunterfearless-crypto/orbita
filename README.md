# Órbita

Juego infinito de un toque hecho con Godot 4.7. Una chispa salta de órbita en órbita alrededor de planetas que suben sin fin.

- **Jugar en PC**: abre la carpeta con Godot 4.7 y pulsa F5 (espacio, clic o botón A del mando para saltar).
- **Android / Google Play**: lo compila GitHub Actions (`.github/workflows/android.yml`). Pasos completos en [GUIA-PUBLICAR.md](GUIA-PUBLICAR.md).
- **Anuncios**: `config/ads.cfg` (IDs de prueba de Google hasta que pongas los tuyos).
- **Ficha de la tienda**: `store/ficha-play-store.md`, icono, gráfico destacado y capturas en `store/`.
- **Política de privacidad**: `docs/index.html`.
- **Bot de pruebas**: `godot --path . -- --autoplay --seconds=60` juega solo e imprime la puntuación.

## Estructura
- `scripts/game.gd`: mundo (planetas, chispa, cámara, peligros, dibujo).
- `scripts/ui.gd`: menú, marcador, pausa, fin de partida y tienda de chispas.
- `scripts/main.gd`: une juego, interfaz y anuncios; botón Atrás de Android.
- `autoload/save.gd`, `autoload/sfx.gd` (sonido sintetizado), `autoload/ads.gd` (AdMob).
