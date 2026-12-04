Suivi moto (Flutter)

Application Android de suivi des entrées/sorties de tes motos : plusieurs motos, contrats de livraison avec reversement au livreur, comparateur fixe/contrat.


Obtenir l'APK sans ordinateur (depuis ton téléphone)


Crée un compte gratuit sur github.com, puis un nouveau dépôt (New repository), nom : suivi-moto.

Dans le dépôt : Add file > Create new file. Dans le champ du nom, tape pubspec.yaml, colle le contenu du fichier pubspec.yaml du ZIP, puis Commit changes.

Recommence avec le nom lib/main.dart (en tapant la barre oblique /, GitHub crée le dossier) et le contenu de main.dart.

Recommence avec le nom .github/workflows/build-apk.yml et le contenu du fichier du même nom.

Va dans l'onglet Actions : la compilation démarre toute seule (5 à 10 minutes). Si rien ne démarre, ouvre « Build APK Android » puis Run workflow.

Quand c'est vert, ouvre la page d'accueil du dépôt, section Releases à droite : télécharge app-release.apk.

Ouvre l'APK sur ton téléphone. Android demande d'autoriser l'installation depuis ce navigateur : accepte.


Remarques


Le dossier android/ est généré automatiquement pendant la compilation par flutter create. lib/main.dart et pubspec.yaml ne sont pas modifiés.

L'APK est signé avec la clé de test Flutter : suffisant pour ton usage personnel, pas pour le Play Store.

Les données sont stockées sur le téléphone. Elles ne sont pas partagées avec la version web.

