# Sécurité

## Signaler une vulnérabilité

Ne pas ouvrir d'issue publique. Utiliser le
[signalement privé de GitHub](https://github.com/K0bus/ZenPuzzleHub/security/advisories/new).
Réponse sous 7 jours.

## Versions suivies

Seule la dernière version publiée reçoit des correctifs.

## Surface d'attaque

L'application ne demande aucune permission système Android, n'accède pas au réseau et
ne stocke que sa progression, localement (`shared_preferences`). Les APK
publiés sont signés, accompagnés de leurs sommes SHA-256 et d'une attestation
de provenance vérifiable avec `gh attestation verify`.
