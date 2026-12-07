# NEXA

Application de bureau NEXA, construite avec Flutter et Dart.

## Prérequis

- Flutter stable
- Dart inclus avec Flutter
- Windows (pour lancer ou compiler l'application)

## Lancer en local

```bash
flutter pub get
flutter run -d windows
```

## Créer l'installateur Windows

Le workflow GitHub Actions génère automatiquement, à chaque push sur `main` :

- `NEXA-Setup.exe` : installateur Windows avec raccourci dans le menu Démarrer, raccourci bureau optionnel et désinstallation.
- `NEXA-Windows-Portable.zip` : version portable sans installation.

L'installateur est publié dans les Releases GitHub après la compilation.

## Icône

Le visuel de l'application est défini dans `assets/nexa_icon.svg`. Le workflow le convertit au format ICO Windows avant la compilation.
