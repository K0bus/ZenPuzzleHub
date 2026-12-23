# Publier une version

## 1. Une fois : la clé de signature

Générer la clé (à **sauvegarder hors du dépôt**, sa perte empêche toute mise à
jour de l'app installée) :

```bash
keytool -genkeypair -v -keystore ~/zenpuzzlehub-release.jks \
  -keyalg RSA -keysize 4096 -validity 10000 -alias zenpuzzlehub
```

La déclarer dans l'environnement GitHub `release` (qui n'accepte que les tags
`v*`) :

```bash
base64 -w0 ~/zenpuzzlehub-release.jks | gh secret set ANDROID_KEYSTORE_BASE64 --env release
gh secret set ANDROID_KEYSTORE_PASSWORD --env release
gh secret set ANDROID_KEY_ALIAS --env release --body zenpuzzlehub
gh secret set ANDROID_KEY_PASSWORD --env release
```

`gh secret set` sans `--body` demande la valeur de façon masquée.

Pour signer en local, créer `android/key.properties` (ignoré par git) :

```properties
storeFile=/home/<moi>/zenpuzzlehub-release.jks
storePassword=…
keyAlias=zenpuzzlehub
keyPassword=…
```

## 2. À chaque version

1. Ouvrir une PR `chore: version X.Y.Z` qui monte `version:` dans
   `pubspec.yaml` (`X.Y.Z+N`, `N` = versionCode, toujours croissant).
2. La merger.
3. Taguer le commit de `main` et pousser le tag :

   ```bash
   git switch main && git pull
   git tag -a vX.Y.Z -m "vX.Y.Z"
   git push origin vX.Y.Z
   ```

Le workflow `Release` vérifie que le tag correspond au `pubspec.yaml`, relance
les tests, construit l'APK et l'AAB signés, vérifie que la signature n'est pas
celle de debug, calcule les SHA-256, crée l'attestation de provenance puis la
GitHub Release avec des notes générées depuis les PR.

Un tag avec suffixe (`v0.3.0-beta.1`) produit une pré-release.

Les tags `v*` sont protégés : ni suppression ni déplacement. Une version ratée
se corrige par une nouvelle version.

## APK de test (CI)

- **Pull request** : le job « Build Android » joint l'APK arm64 en artefact
  (7 jours, connexion GitHub requise), avec le lien dans le résumé du job.
- **Merge sur `main`** : le workflow `Build continu` remplace la pré-release
  [`nightly`](../../releases/tag/nightly) avec un APK par architecture
  (`arm64-v8a` pour presque tous les téléphones). Lien public et stable.

Ces APK sont signés avec `android/ci-test.keystore`, une clé de test
**publique** (mot de passe `android`) : les builds se mettent à jour les uns
par-dessus les autres, mais ne remplacent pas une version officielle signée
avec la vraie clé (désinstaller d'abord).
