# P4 — Livraison et chaîne d'approvisionnement

## Objectif

Cette contribution P4 prépare les contrôles de sécurité et la traçabilité des images avant leur livraison :

1. **Docker** — construire l'image du microservice.
2. **Trivy** — rechercher les vulnérabilités HIGH et CRITICAL ; le script arrête le pipeline si le scan retourne un échec.
3. **Syft** — générer un SBOM au format SPDX JSON.
4. **Harbor** — publier l'image dans le projet `omnipay`.
5. **Cosign** — signer l'image et vérifier sa signature avec la clé publique.

Le script d'intégration est `scripts/ci-supply-chain-pipeline.sh`.

## Secrets et prérequis CI

Les valeurs sensibles ne doivent pas être enregistrées dans Git. L'agent Jenkins doit recevoir ces variables via Jenkins Credentials :

- `HARBOR_USERNAME`
- `HARBOR_PASSWORD`
- `COSIGN_PASSWORD`

L'agent doit aussi disposer de Docker, Trivy, Syft et Cosign, ainsi que de la paire de clés Cosign fournie de manière sécurisée. La clé privée ne doit jamais être commitée.

Le script attend un Dockerfile dans `services/<service>/Dockerfile`. Le code source des microservices doit donc être présent dans le workspace Jenkins avant son exécution.

## Exemple d'appel

```bash
./scripts/ci-supply-chain-pipeline.sh transaction <image-tag>
```

## État de validation

- [x] Script versionné dans la branche P4.
- [x] Vérification des dépendances et des prérequis ajoutée.
- [x] Contrôle Trivy avec seuil HIGH/CRITICAL ajouté.
- [x] Génération et contrôle de présence du SBOM Syft ajoutés.
- [x] Authentification Harbor via `--password-stdin`.
- [x] Signature et vérification Cosign ajoutées.
- [ ] Exécution complète avec un Dockerfile réel et un agent Jenkins.
- [ ] Publication dans un Harbor opérationnel.
- [ ] Vérification de signature sur une image publiée.

Les cases non cochées sont des validations à effectuer : la présence du script dans Git ne signifie pas que ces services ont déjà été déployés ou testés de bout en bout.

## Intégration avec Jenkins

Le propriétaire du Jenkinsfile doit appeler ce script après la récupération du code source et après avoir injecté les credentials requis. La configuration du webhook SonarQube et le Quality Gate doivent être vérifiés avec l'instance SonarQube réellement déployée avant d'être déclarés opérationnels.
