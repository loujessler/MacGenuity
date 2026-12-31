<p align="center">
  <img src="MacGenuity/Resources/AppIcon.png" width="104" height="104" alt="">
</p>
<h1 align="center">MacGenuity</h1>
<p align="center"><a href="README.md" lang="en">English</a> · <a href="README.de.md" lang="de">Deutsch</a> · <strong>Français</strong> · <a href="README.pt-BR.md" lang="pt-BR">Português (Brasil)</a> · <a href="README.ru.md" lang="ru">Русский</a></p>
<p align="center"><strong>Pilotez vos appareils HyperX depuis la barre des menus de votre Mac.</strong></p>
<p align="center">Consultez la batterie, le niveau DPI et l’éclairage de votre souris en un coup d’œil. Gérez votre micro et configurez vos appareils compatibles dans les réglages.</p>
<p align="center">
  <a href="https://github.com/loujessler/MacGenuity/releases/latest"><img src="https://img.shields.io/badge/Télécharger_pour_macOS-A71933?style=for-the-badge&amp;logo=apple&amp;logoColor=white" alt="Télécharger MacGenuity pour macOS"></a>
</p>
<p align="center">macOS 13 ou ultérieur · Apple Silicon et Intel</p>
<p align="center">
  <a href="#installation">Installation</a> ·
  <a href="#appareils-compatibles">Appareils compatibles</a> ·
  <a href="CHANGELOG.md">Notes de version</a>
</p>

![MacGenuity en modes sombre et clair, avec une Pulsefire Haste Wireless en charge par USB et un SoloCast dont le son est coupé.](docs/menu-preview.png)

<p align="center"><sub>MacGenuity 1.1.2</sub></p>

## Fonctionnalités

- **Suivre la batterie.** L’anneau dans la barre des menus indique le pourcentage de batterie et l’état de charge. Les réglages proposent une alerte de batterie faible et un historique sur dix heures. Lorsque la souris est en veille, le dernier relevé reste visible pendant deux heures au maximum.
- **Régler la souris.** Avec la Pulsefire Haste Wireless d’origine, le menu affiche le niveau DPI actif et l’éclairage de la molette. Les réglages permettent de modifier cinq niveaux DPI, d’enregistrer des préréglages d’éclairage et de réaffecter les boutons compatibles.
- **Régler le défilement.** Dans **Réglages → Général → Molette de la souris**, réglez la vitesse de 0,5× à 3×, activez le défilement fluide ou inversez le sens. Le module [SmoothWheel](https://github.com/AntonMazur/SmoothWheel) nécessite l’autorisation Accessibilité. Il agit sur toutes les molettes classiques sans modifier les gestes du trackpad.
- **Gérer le micro.** Vérifiez si le son est coupé et si le micro est l’entrée par défaut. Réglez le niveau d’entrée sur les modèles compatibles et commandez la sourdine matérielle de certaines révisions du SoloCast. Le QuadCast 2 S dispose aussi d’un éditeur d’éclairage LED par LED. Sélectionnez une LED avec les flèches et colorez-la avec la barre d’espace.

## Installation

1. Téléchargez le DMG universel. [Dernière version stable](https://github.com/loujessler/MacGenuity/releases/latest)
2. Ouvrez le DMG, faites glisser **MacGenuity** dans **Applications**, puis lancez l’app.
3. Cliquez sur l’icône de MacGenuity ou sur l’anneau de batterie dans la barre des menus. Ouvrez **Réglages → Appareils** pour configurer un appareil connecté. Pour quitter, faites un clic droit ou un Contrôle-clic sur l’icône et choisissez **Quitter MacGenuity**.

Ouvrez **Réglages → Général → Langue** pour choisir la langue de MacGenuity. Sélectionnez **Langue du système** pour suivre macOS. Cliquez sur **Relancer pour changer de langue** ou attendez la prochaine ouverture de l’app.

Dans **Réglages → Général → Apparence**, choisissez le mode clair, le mode sombre ou l’apparence de macOS.

Pour mettre l’app à jour, choisissez **Plus → Rechercher des mises à jour…** dans la barre des menus ou **Réglages → Général → Rechercher des mises à jour…**. Sparkle vérifie les signatures du flux de mises à jour et du téléchargement. La rubrique **Général** permet aussi d’activer la recherche et l’installation automatiques. Pour une version antérieure à 0.4.0, effectuez une première mise à jour par DMG.

<details>
<summary>Premier lancement et autorisations</summary>

Les versions publiques utilisent une signature ad hoc. Téléchargez le DMG et le fichier `SHA256SUMS` de la même version, puis exécutez `shasum -a 256 -c SHA256SUMS` dans le dossier de téléchargement. Si Gatekeeper bloque l’app vérifiée, sélectionnez **Réglages Système → Confidentialité et sécurité → Ouvrir quand même** lorsque macOS le propose.

Autorisez la **Surveillance de l’entrée** si MacGenuity la demande, puis relancez l’app. Une mise à jour signée ad hoc peut nécessiter une nouvelle autorisation. Dans la fenêtre de demande d’accès, **Déjà activé ?** permet de réinitialiser une entrée obsolète. MacGenuity utilise USB HID pour lire et configurer les périphériques compatibles, et CoreAudio pour les commandes du micro.

</details>

## Appareils compatibles

| Appareil | Fonctions prises en charge |
| --- | --- |
| **Pulsefire Haste Wireless** (PF002) | Batterie et charge, niveaux DPI, éclairage de la molette, affectation des boutons et version du micrologiciel. Le câble et le récepteur sans fil ont été testés sur le matériel. |
| **Pulsefire Haste 2 Wireless** | Suivi de la batterie via le récepteur. Les tests du protocole passent. La vérification sur le matériel reste à faire. |
| **SoloCast** | Niveau d’entrée, fréquence d’échantillonnage et état de l’entrée par défaut. La révision USB testée permet de commander la sourdine matérielle. Les autres révisions utilisent le capteur tactile. |
| **QuadCast 2 S** | Commandes audio, éditeur de 108 LED, effets spatiaux, animations personnalisées et retour à l’éclairage intégré du micro. |
| **Autres micros Cast** | Commandes et propriétés exposées par l’appareil via CoreAudio. |
| **Autres souris Pulsefire** | Prise en charge variable selon le modèle via le profil NGENUITY générique. |

<details>
<summary>Commandes de la Pulsefire Haste Wireless</summary>

MacGenuity reconnaît la même souris grâce à son identifiant interne, qu’elle soit connectée au récepteur (`03F0:028E`) ou par câble USB (`03F0:048E`). Les réglages affichent une seule ligne avec la connexion active. Le menu indique le niveau DPI, l’état de charge et la couleur de la molette. Si le récepteur signale une mise en veille, bougez la souris pour la réveiller.

Réglez la sensibilité de 200 à 16 000 DPI par pas de 100. La molette propose les effets **Fixe**, **Respiration**, **Spectre** et **Fondu au clic**. L’aperçu en direct enregistre les modifications lorsque vous cessez de régler les valeurs. Les boutons central, latéraux et DPI sont réaffectables sous **Réglages → Appareils → Boutons**.

Par défaut, le bouton latéral arrière envoie **Mouse4** et celui de devant **Mouse5**. Pour rétablir ces fonctions après les raccourcis des versions 1.0.1 ou 1.0.2, réglez **Bouton latéral arrière** sur **Souris → Retour** et **Bouton latéral avant** sur **Souris → Suivant**, puis cliquez sur **Appliquer**.

</details>

<details>
<summary>Le SoloCast indique « Son coupé dans macOS »</summary>

Si une app d’appel indique que le SoloCast est coupé alors que vos interlocuteurs vous entendent, cherchez la mention **Son coupé dans macOS**. Cliquez sur **Réactiver le son dans macOS** pour réactiver cette entrée au niveau du système. La sourdine matérielle a été vérifiée sur le périphérique USB `03F0:078B`, révision `4112`.

</details>

## Aide

Ouvrez **Plus → Diagnostic…** pour consulter les interfaces USB détectées, les profils associés et les journaux filtrables. Pour signaler un problème, précisez la version de l’app, le modèle, la connexion et la commande ou la mesure en cause. Les identifiants USB du fabricant et du produit figurent sous **Réglages → Appareils → Détails de l’appareil** et dans **Diagnostic**. [Signaler un problème](https://github.com/loujessler/MacGenuity/issues/new)

## Compiler les sources

Installez les outils de ligne de commande Xcode avec `xcode-select --install`, puis exécutez les commandes suivantes à la racine du dépôt.

```bash
./build.sh
open build/MacGenuity.app
```

<details>
<summary>Notes de développement, tests et distribution</summary>

Les vues SwiftUI observent un `DeviceViewModel` isolé sur le MainActor. Les requêtes HID s’exécutent sur l’acteur du service de périphériques. Les profils assurent l’identification, l’encodage des paquets et le décodage des réponses. Les observateurs CoreAudio suivent l’état du micro. Sparkle gère les mises à jour.

```bash
bash Tests/Regression/run.sh
bash Tests/QuadCast2S/run.sh
swift Tests/Regression/DonationTests.swift
python3 -B Tests/Regression/release_test.py
python3 Tests/Regression/installer_test.py
python3 Tests/Regression/relaunch_test.py
python3 Tests/Regression/relaunch_test.py --reset
```

### TCC et signature du code

Utilisez une identité de développement stable pour conserver les autorisations macOS entre deux compilations. Par ordre de priorité, `build.sh` choisit `HYPERX_SIGN_IDENTITY`, une identité `MacGenuity Dev`, puis une identité Apple Development. À défaut, il signe ad hoc.

Exécutez les commandes ci-dessous pour créer et vérifier un DMG universel en local. `build.sh` recrée le dossier `build/` à chaque exécution.

```bash
HYPERX_UNIVERSAL=1 HYPERX_SIGN_IDENTITY=- HYPERX_ALLOW_DEBUG=0 ./build.sh
bash tools/package-dmg.sh
```

Pour publier une version stable, augmentez la version publique et le numéro de compilation, mettez à jour le journal des modifications et étiquetez le commit avec `vX.Y.Z`. La CI teste les versions Apple Silicon et Intel et publie le DMG, sa somme de contrôle et le flux Sparkle signé avec Ed25519. [Procédure de publication](.github/workflows/ci.yml)

Les journaux sont conservés dans `~/Library/Logs/MacGenuity/MacGenuity.log` avec rotation à 5 Mo.

**Références des protocoles**

- Haste Wireless d’origine. [Captures USB](https://github.com/evan-razzaque/open-pulsefire-haste/tree/294f7f0edf6d8f4e1db668d08a85828c452c9f69/captures) · [Protocole PF002](https://raw.githubusercontent.com/okms/haste-control/472226f96dfc50ecc81f3657b615cea109651f1a/docs/PROTOCOL.md)
- Rapports de batterie de la Haste 2 Wireless. [Client Linux](https://raw.githubusercontent.com/Tammo0987/hyperx-battery/2cac0deb57efd5979a76d89394929484d612848b/src/device.rs) · [Client multiplateforme](https://raw.githubusercontent.com/vitaliishchudlo/haste2-battery-status/production/src/haste2_battery/protocol.py)
- Descripteurs capturés du QuadCast 2 S et géométrie LampArray. [Notes sur le protocole](docs/quadcast-2s-protocol.md)
- Références OpenRGB pour travailler sur les claviers Alloy, le Fury Ultra et le Pulsefire Mat. [Alloy Origins Core](https://github.com/CalcProgrammer1/OpenRGB/tree/master/Controllers/HyperXKeyboardController/HyperXAlloyOriginsCoreController) · [Tapis de souris HyperX](https://github.com/CalcProgrammer1/OpenRGB/tree/master/Controllers/HyperXMousematController)

</details>

## À propos

MacGenuity est un projet indépendant et open source sous licence MIT. Les contributions sont les bienvenues, en particulier les profils vérifiés sur le matériel. [Contribuer](CONTRIBUTING.md) · [Créer un profil](MacGenuity/Infrastructure/HID/Profiles/PROFILES.md) · [Soutenir le développement](https://loujessler.github.io/MacGenuity/) · [Licence](LICENSE)
