# Wardrobe Forever

Addon pour World of Warcraft: Forever, interface **16001**. Les ensembles sont créés et modifiés dans le gestionnaire Blizzard. Wardrobe Forever ajoute les transferts de banque, les règles de changement et une barre d’accès rapide. Les réglages sont propres à chaque personnage.

L’interface suit la langue du client WoW. Le français, l’anglais, l’allemand, l’espagnol, le portugais du Brésil, le russe, le coréen et le chinois traditionnel sont disponibles. Les autres langues utilisent l’anglais.

## Installation

Télécharge le projet avec **Code → Download ZIP** sur GitHub. Décompresse l’archive, puis copie son dossier `WardrobeForever` dans `_forever_/Interface/AddOns/`. Relance WoW et active **Wardrobe Forever** dans la liste des addons.

Le guide s’ouvre au premier lancement de l’addon sur chaque personnage. Retrouve-le ensuite dans **Options → Ouvrir le guide de démarrage**.

## Premier essai

1. Lance WoW Forever et vérifie que **Wardrobe Forever** est activé dans la liste des addons.
2. Ouvre `/wf`. Dans **Ensembles**, clique sur **Nouveau**, donne un nom à l’ensemble et coche les pièces actuellement équipées à y inclure. Pour un ensemble **Plongée**, coche seulement la pièce à changer. Tu peux aussi gérer tes ensembles dans le gestionnaire Blizzard.
3. Clique sur l’icône **Wardrobe Forever** dans la rangée du haut de la fenêtre du personnage ou tape `/wf`. Dans **Règles**, associe **Combat** à la spécialisation principale et ajoute une règle **Sous l’eau** pour **Plongée**.
4. Plonge hors combat puis remonte à la surface. Le set **Plongée** doit s’appliquer à l’immersion et **Combat** au retour. Si deux règles s’appliquent, la première règle active dans la liste l’emporte.
5. Ouvre la banque personnelle et clique sur l’icône **Wardrobe Forever** au-dessus des onglets de banque. Choisis un set dans le panneau, puis clique sur **Déposer** ou **Retirer**. Le panneau affiche la progression, le résultat et la raison lorsqu’une action est indisponible. Par défaut, le dépôt prend uniquement les pièces dans tes sacs. Dans **Options → Banque**, tu peux autoriser le dépôt des pièces portées, qui reste soumis à confirmation. Les pièces partagées entre ensembles suivent le déplacement de la pièce réelle.

## Fiche des ensembles

Dans **Ensembles**, clique sur un nom à gauche pour afficher sa fiche et survole une pièce pour lire son infobulle. **Équiper** applique l’ensemble sélectionné. Les pièces mémorisées restent consultables après fermeture de la banque. Si le lien exact n’est pas connu, la fiche indique **Version de base** lorsque les données génériques de l’objet sont disponibles.

Pour un ensemble partiel, utilise **Nouveau**, saisis ton nom, puis coche uniquement les pièces à enregistrer. Équiper cet ensemble laisse les emplacements ignorés tels quels. L’ensemble est disponible dans les règles et le gestionnaire Blizzard.

## Règles et accès rapide

| Condition | Valeur |
|---|---|
| Sous l’eau, En nageant, Sur une monture, Champ de bataille / arène | Aucun paramètre |
| Zone | Nom affiché de la zone ou sous-zone, ou ID de carte |
| Instance | Vide pour toute instance, ou nom, ID, `donjon`, `raid` ou `champ de bataille` |
| Posture ou forme | Vide pour toute forme, `0` pour aucune, indice de la forme ou ID du sort |
| Aura | Nom affiché ou ID du sort |

À la sortie d’une règle, l’addon applique le set de spécialisation configuré ou restaure l’ensemble natif porté à l’entrée. Ce deuxième cas suppose que la tenue précédente corresponde à un ensemble enregistré. Un choix manuel effectué depuis Wardrobe prend la main jusqu’à la prochaine transition de règle ou de spécialisation. L’onglet **Règles** indique quelle règle correspond à la situation, si elle est appliquée et ce qui retarde un changement.

- Active la barre dans **Options → Barre d’équipement** ou avec `/wf bar`. Déplace-la avec **Maj + glisser** sur son premier bouton. Ce bouton propose les ensembles et le choix des emplacements. Les boutons d’équipement ouvrent la liste des pièces compatibles dans les sacs et signalent lorsque le combat bloque les remplacements.
- Les boutons **Bijou 1** et **Bijou 2** proposent une rotation facultative. Ajoute les bijoux activables dans l’ordre souhaité. Hors combat, à partir de 30 secondes après l’utilisation détectée du bijou porté, Wardrobe équipe le premier bijou prêt de la liste qui se trouve dans tes sacs. Le menu **Rotation des bijoux** contient aussi une démonstration animée.
- `/wf equip Nom de l’ensemble` s’utilise dans une macro. `/wf bank` dépose l’ensemble sélectionné et `/wf bags` le retire. `/wf auto off` suspend les règles, `/wf auto on` les réactive et `/wf apply` les réévalue. `/wf status` affiche la version et l’état courant.
- Les raccourcis **Wardrobe Forever** se configurent dans les raccourcis clavier de WoW.

![Barre Wardrobe Forever avec les boutons des ensembles, des bijoux et des armes](EquipmentBar.png)

## Comparaison des objets

Dans `/wf`, ouvre **Options** et coche **Comparer les objets aux ensembles**, puis coche les ensembles souhaités dans **Ensembles à comparer**. L’aperçu à droite réagit à ces choix et au réglage de surbrillance. Survole une pièce d’équipement pour voir les pièces correspondantes et les écarts de statistiques dans les infobulles latérales. Si l’espace manque, le nombre de comparaisons masquées s’affiche. Les pièces déjà portées sont masquées. Les choix sont conservés si tu désactives la comparaison.

Ouvre ta banque personnelle pour que Wardrobe Forever mémorise les pièces d’ensemble qui s’y trouvent. Banque fermée, l’infobulle utilise le lien exact de la dernière lecture disponible, avec ses enchantements, et l’indique à côté de la pièce.

Le bouton **Wardrobe Forever** de la minicarte ouvre le même panneau. Fais-le glisser avec le bouton gauche pour le déplacer le long du bord. Sa position est mémorisée pour ce personnage. L’onglet **Options** permet de masquer le bouton. Tu peux toujours rouvrir le panneau avec `/wf`.

## Tester chaque version

Une jonction Windows dans le dossier `_forever_/Interface/AddOns/WardrobeForever` pointe directement vers le dossier `WardrobeForever` de ce projet. Fais `/reload` après une modification d’un fichier Lua existant. Pour le premier chargement ou après un changement du manifeste ou des raccourcis XML, ferme et relance WoW.

Pour recréer la jonction sur ce PC depuis PowerShell, exécute `.\Installer-Test.ps1` à la racine du projet. Si le jeu est installé ailleurs, passe le chemin de son dossier `_forever_` avec `-ForeverPath`.

Cette version couvre les usages principaux repérés dans ItemRack. La limite de sets est celle du gestionnaire Blizzard. Les scripts Lua personnalisés, les files de rotation générales et les échanges d’armes en combat sont hors périmètre. Le [dossier de recherche](RECHERCHE.md) recense les addons comparés et les retours de joueurs.
