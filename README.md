# Mac Chat Companion (prototype 0.😅 — navigateur de secours)
Un compagnon macOS indépendant et non officiel : accès au vrai site https://chatgpt.com dans le navigateur habituel, console native, et WebKit intégré facultatif.

## Installation avec Xcode (recommandé)

1. Télécharge le ZIP à nouveau et décompresse-le.
2. Double-clique sur **MacChatCompanion.xcodeproj**.
3. Dans Xcode 12.4, choisis le schéma MacChatCompanion et la destination My Mac (Mon Mac), puis clique sur ▶ Run.
4. Aucun compte de développeur ni signature de distribution n’est nécessaire pour ce test local.

## Installation alternative (Terminal)
Cible source : macOS 10.15 Catalina ou ultérieur (Intel ou Apple Silicon). La compatibilité du site avec le WebKit de ta version de macOS dépend du site ; ce n'est pas garanti sur un système ancien. Le premier prototype s'est lancé sur un iMac, mais le site intégré est resté blanc. Cette correction n’a pas encore été compilée sur Mac.

1. Télécharge ce dépôt (Code → Download ZIP), puis décompresse-le.
2. Ouvre Terminal, écris `bash ` (avec un espace), glisse `Installer.command` dans Terminal et appuie sur Entrée. Les outils de compilation Apple gratuits sont nécessaires ; l'installateur indique comment les installer s'ils manquent.
3. L'application locale est créée dans le dossier décompressé et ouverte. Tu peux ensuite la déplacer dans Applications.

Pas de compte développeur Apple, pas d'API payante, pas de serveur local, pas d'installation d'extension. Clique d'abord sur « Ouvrir ChatGPT ». Le navigateur système démarre avec sa propre session. Si ton navigateur actuel est trop ancien, essaie Firefox compatible avec ton Mac. « Essayer intégré » reste facultatif : erreurs de navigation, arrêt du processus et délai de 25 secondes affichent une solution de secours ; si la page reste blanche après navigation, utilise le navigateur externe. La session externe n'est pas transférée dans WebKit.

## Utilisation
1. Dans le chat, demande un diagnostic ou une commande adaptée à ton Mac.
2. Copie la commande proposée dans la console locale. Choisis éventuellement le dossier.
3. Clique sur « Vérifier et exécuter… ». Lis intégralement la commande affichée et confirme uniquement si tu es d'accord.
4. Si nécessaire, utilise « Copier le résultat », vérifie qu'il ne contient pas de donnée sensible et colle-le dans le chat pour continuer.

Le bouton Infos Mac propose trois commandes de diagnostic locales en lecture seule. La console ne demande jamais de mot de passe administrateur. Elle n'est pas un bac à sable : une commande approuvée dispose des droits de ton compte. Les commandes interactives et administrateur ne sont pas prises en charge. La sortie est bornée à 256 Ko. Arrêter demande la fin du processus principal, pas nécessairement celle de tous ses descendants.

## OCR local (macOS Catalina)

- **OCR image…** sélectionne une image sur ton Mac. **Capturer une zone…** demande de sélectionner une partie de l’écran (macOS peut demander une permission d’enregistrement de l’écran).
- Le texte détecté par Apple Vision apparaît dans la console. L’image temporaire d’une nouvelle capture est effacée après la lecture. La précision et les langues prises en charge dépendent de la version de macOS.
- Relis le texte, copie-le puis colle-le dans ChatGPT. Tu peux aussi joindre toi-même la photo au site si ton compte le permet. Le logiciel ne surveille pas tes quotas et ne transmet aucune image automatiquement.

## Améliorer le logiciel avec ChatGPT / Codex

Le bouton **Améliorer avec Codex** ouvre le service officiel https://chatgpt.com/codex dans le navigateur. Connecte ton compte ChatGPT et le dépôt public `applicationmobile044-jpg/Mac-Chat-Companion-Public` uniquement. Suivant les fonctions et limites de ton offre, Codex peut lire le dépôt, proposer des modifications sur une branche et exécuter des tests dans son environnement. Voir [l’aide officielle](https://help.openai.com/en/articles/20001545-using-codex-cloud). Il ne reçoit pas pour autant l’accès à ton Mac ni à tes identifiants.

Demande un changement ciblé et teste-le, relis la proposition sur GitHub puis accepte-la si elle convient. Télécharge les nouvelles sources et relance Xcode pour installer la version vérifiée. Le bouton Diagnostic copie uniquement la version macOS et l’état de chargement, à relire avant partage. Il n'envoie pas les données tout seul. Pas d'API payante ajoutée, pas de réinstallation automatique ni de boucle sans contrôle.

## Limite importante
Le site ChatGPT ne dispose d'aucune API de contrôle de cette application. Une simple fenêtre WebKit ne donne pas au modèle accès au Mac. Le transfert des commandes et résultats est volontairement manuel : pas de récupération automatique des messages, pas d'exécution de texte de pages web, pas de pont JavaScript exposé. Une intégration réellement autonome nécessiterait un client doté d'une interface d'outils officiellement compatible, des permissions explicites et une validation côté utilisateur.

## Vérification sur Mac
- Ouvrir l’app : vérifier que l’écran d’accueil est visible sans WebKit, puis ouvrir ChatGPT et Codex dans le navigateur. Essayer WebKit : confirmer le rendu ou le message de secours. Vérifier le diagnostic sans données de compte.
- Appuyer sur Infos Mac, puis annuler : aucune exécution.
- Valider les trois commandes ; vérifier version macOS, architecture et espace disque.
- Saisir `printf 'Bonjour Mac\\n'`, valider et vérifier le résultat.
- Vérifier le bouton Copier, sans coller de contenu privé dans ChatGPT.
- Ne pas tester avec des commandes destructrices, ni un compte administrateur.

Logiciel indépendant, non affilié à OpenAI. Le site et l'accès au compte sont fournis par OpenAI.
