import '../data/shelf_store.dart' show BackupProblem;
import '../domain/calendar_date.dart';
import '../domain/item.dart';
import '../domain/label_parser.dart';
import '../domain/label_rule.dart';
import '../domain/settings.dart';
import 'shelf_strings.dart';

/// French counts 0 and 1 as singular: « 0 jour », « 1 jour », « 2 jours ».
String _plural(int count, String one, String other) =>
    count < 2 ? one : other;

String _days(int count) => '$count ${_plural(count, 'jour', 'jours')}';

String _products(int count) =>
    '$count ${_plural(count, 'produit', 'produits')}';

/// A no-break space goes before a colon, and a narrow one before a question
/// mark and inside guillemets.
const String _colon = '\u00A0:';
const String _question = '\u202F?';

String _quote(String text) => '«\u202F$text\u202F»';

/// French. "Shelf" is rendered as « stock », an item as « produit » and the
/// digest as « résumé ». Android's own word for settings is « Paramètres ».
class FrenchStrings extends ShelfStrings {
  const FrenchStrings();

  static const List<String> _months = [
    'janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin', //
    'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.',
  ];

  static const List<String> _monthsLong = [
    'janvier', 'février', 'mars', 'avril', 'mai', 'juin', //
    'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre',
  ];

  static const List<String> _weekdays = [
    'lun.', 'mar.', 'mer.', 'jeu.', 'ven.', 'sam.', 'dim.', //
  ];

  static const List<String> _weekdaysCapitalized = [
    'Lun.', 'Mar.', 'Mer.', 'Jeu.', 'Ven.', 'Sam.', 'Dim.', //
  ];

  /// The first of the month is « 1er ».
  static String _dayOfMonth(int day) => day == 1 ? '1er' : '$day';

  @override
  AppLanguage get language => AppLanguage.fr;

  // ------------------------------------------------------------------ dates

  @override
  String shortDate(CalendarDate date, {CalendarDate? today}) {
    final base = '${_dayOfMonth(date.day)} ${_months[date.month - 1]}';
    if (today != null && today.year == date.year) return base;
    return '$base ${date.year}';
  }

  @override
  String dateWithWeekday(CalendarDate date, {CalendarDate? today}) =>
      '${_weekdays[date.weekday - 1]} ${shortDate(date, today: today)}';

  @override
  String monthYear(CalendarDate date) =>
      '${_monthsLong[date.month - 1]} ${date.year}';

  @override
  String unambiguousDate(CalendarDate date) =>
      '${_dayOfMonth(date.day)} ${_monthsLong[date.month - 1]} ${date.year}';

  @override
  String digestWeekday(CalendarDate date) =>
      _weekdaysCapitalized[date.weekday - 1];

  @override
  String get relativeToday => 'aujourd’hui';

  @override
  String get relativeTomorrow => 'demain';

  @override
  String get relativeYesterday => 'hier';

  @override
  String spanDays(int days) => _days(days);

  @override
  String spanMonths(int months) => '$months mois';

  @override
  String spanYears(int years) => '$years ${_plural(years, 'an', 'ans')}';

  @override
  String inSpan(String span) => 'dans $span';

  @override
  String spanAgo(String span) => 'il y a $span';

  @override
  String get dayToday => 'Aujourd’hui';

  @override
  String get dayTomorrow => 'Demain';

  @override
  String get dayYesterday => 'Hier';

  // -------------------------------------------------------------- durations

  @override
  String duration(ShelfDuration duration) {
    if (duration.isSameDay) return 'le jour même';
    final amount = duration.amount;
    return switch (duration.unit) {
      DurationUnit.day => _days(amount),
      DurationUnit.week => '$amount ${_plural(amount, 'semaine', 'semaines')}',
      DurationUnit.month => '$amount mois',
      DurationUnit.year => '$amount ${_plural(amount, 'an', 'ans')}',
    };
  }

  @override
  String durationUnit(DurationUnit unit) => switch (unit) {
    DurationUnit.day => 'jours',
    DurationUnit.week => 'semaines',
    DurationUnit.month => 'mois',
    DurationUnit.year => 'ans',
  };

  // ------------------------------------------------------- the label rules

  @override
  String spotName(StorageSpot spot) => switch (spot) {
    StorageSpot.fridge => 'Frigo',
    StorageSpot.freezer => 'Congélateur',
    StorageSpot.pantry => 'Placard',
    StorageSpot.bathroom => 'Salle de bain',
    StorageSpot.medicine => 'Pharmacie',
    StorageSpot.other => 'Autre',
  };

  @override
  String dateOrderName(DateOrder order) => switch (order) {
    DateOrder.dayFirst => 'Jour en premier',
    DateOrder.monthFirst => 'Mois en premier',
    DateOrder.yearFirst => 'Année en premier',
  };

  @override
  String dateOrderExample(String example) =>
      '$example correspond au 31 décembre 2026';

  @override
  String dateKindName(DateKind kind) => switch (kind) {
    DateKind.useBy => 'À consommer jusqu’au',
    DateKind.expires => 'Date de péremption',
    DateKind.bestBefore => 'À consommer de préférence avant',
    DateKind.freezeBy => 'À congeler avant',
    DateKind.sellBy => 'À vendre avant',
    DateKind.displayUntil => 'En rayon jusqu’au',
  };

  @override
  String printedOnDay(DateKind kind, String date) => switch (kind) {
    DateKind.useBy => 'À consommer jusqu’au $date',
    DateKind.expires => 'Expire le $date',
    DateKind.bestBefore => 'À consommer de préférence avant le $date',
    DateKind.freezeBy => 'À congeler avant le $date',
    DateKind.sellBy => 'À vendre avant le $date',
    DateKind.displayUntil => 'En rayon jusqu’au $date',
  };

  @override
  String printedInMonth(DateKind kind, String month) => switch (kind) {
    DateKind.useBy => 'À consommer jusqu’à fin $month',
    DateKind.expires => 'Expire fin $month',
    DateKind.bestBefore => 'À consommer de préférence avant fin $month',
    DateKind.freezeBy => 'À congeler avant fin $month',
    DateKind.sellBy => 'À vendre avant fin $month',
    DateKind.displayUntil => 'En rayon jusqu’à fin $month',
  };

  @override
  String printedDaySource(DateKind kind) => switch (kind) {
    DateKind.useBy => 'Date limite de consommation',
    DateKind.expires => 'Date de péremption',
    DateKind.bestBefore => 'Date de durabilité minimale',
    DateKind.freezeBy => 'Date limite de congélation',
    DateKind.sellBy => 'Date limite de vente',
    DateKind.displayUntil => 'Date limite en rayon',
  };

  /// « fin mars 2028 » already says that the date runs to the end of the
  /// month.
  @override
  String printedMonthSource(DateKind kind, String month) =>
      printedInMonth(kind, month);

  @override
  String onceOpened(ShelfDuration duration) => duration.isSameDay
      ? 'Le jour même de l’ouverture'
      : '${this.duration(duration)} après ouverture';

  @override
  String keepsAfterOpening(ShelfDuration duration) => duration.isSameDay
      ? 'À finir le jour de l’ouverture'
      : 'Se conserve ${this.duration(duration)} après ouverture';

  @override
  String openedPlus(String date, ShelfDuration duration) =>
      'Ouvert le $date + ${this.duration(duration)}';

  @override
  String fromPurchase(ShelfDuration duration) => duration.isSameDay
      ? 'Le jour même de l’achat'
      : '${this.duration(duration)} après l’achat';

  @override
  String boughtPlus(String? date, ShelfDuration duration) =>
      '${date == null ? 'Acheté' : 'Acheté le $date'} + ${this.duration(duration)}';

  @override
  String get shelfLifeName => 'Durée de conservation';

  @override
  String shelfLifeNeedsProductionDate(ShelfDuration duration) =>
      'Durée de conservation de ${this.duration(duration)} – ajoutez la date '
      'de fabrication';

  @override
  String madeNeedsShelfLife(String date) =>
      'Fabriqué le $date – ajoutez la durée de conservation';

  @override
  String madePlus(String date, ShelfDuration duration) =>
      'Fabriqué le $date + ${this.duration(duration)}';

  @override
  String madeKeeps(String date, ShelfDuration duration) =>
      'Fabriqué le $date, se conserve ${this.duration(duration)}';

  @override
  String keepsFromProduction(ShelfDuration duration) =>
      'Se conserve ${this.duration(duration)} après fabrication';

  @override
  String madeOn(String date) => 'Fabriqué le $date';

  @override
  String parseNote(ParseNote note) {
    final quoted = _quote(note.quote);
    switch (note.kind) {
      case ParseNoteKind.ambiguousDate:
        final date = note.date;
        final read = date == null
            ? 'a été lu selon l’ordre des dates choisi'
            : 'a été lu comme le ${unambiguousDate(date)}';
        return '$quoted $read. Si c’est faux, changez l’ordre des dates dans '
            'les paramètres.';
      case ParseNoteKind.yearAssumed:
        return 'Pas d’année sur $quoted$_colon l’année ${note.date?.year} a '
            'été retenue.';
      case ParseNoteKind.headingMatched:
        return '${_quote(note.heading)} associé à $quoted.';
      case ParseNoteKind.productionDateTaken:
        return '$quoted retenu comme date de fabrication.';
      case ParseNoteKind.shelfLifeWithoutProductionDate:
        final life = note.duration;
        final found = life == null ? '' : ' (${duration(life)})';
        return 'Durée de conservation trouvée$found, mais pas de date de '
            'fabrication. Ajoutez-la ci-dessous.';
      case ParseNoteKind.productionDateWithoutShelfLife:
        return 'Date de fabrication trouvée, mais pas de durée de '
            'conservation. Indiquez combien de temps le produit se conserve.';
      case ParseNoteKind.assumedAfterOpening:
        return '$quoted compté à partir de l’ouverture.';
      case ParseNoteKind.readAsBestBefore:
        return 'Aucune mention près de $quoted$_colon lu comme une date '
            '${_quote('à consommer de préférence avant')}.';
      case ParseNoteKind.ignoredProductionDate:
        return '$quoted ignoré$_colon cela ressemble à une date de '
            'fabrication.';
    }
  }

  @override
  String backupProblem(BackupProblem problem) => switch (problem) {
    BackupProblem.notJson => 'Ce fichier n’est pas un JSON valide.',
    BackupProblem.notShelfLife => 'Ce n’est pas une sauvegarde Shelf-life.',
    BackupProblem.newerVersion =>
      'Cette sauvegarde provient d’une version plus récente de Shelf-life.',
  };

  // ---------------------------------------------------------------- general

  @override
  String get cancel => 'Annuler';

  @override
  String get undo => 'Annuler';

  @override
  String get allow => 'Autoriser';

  @override
  String get more => 'Plus';

  @override
  String get remove => 'Retirer';

  @override
  String get delete => 'Supprimer';

  @override
  String get discard => 'Abandonner';

  @override
  String get clear => 'Effacer';

  @override
  String get options => 'Options';

  @override
  String get fewerDays => 'Moins de jours';

  @override
  String get moreDays => 'Plus de jours';

  @override
  String get tapToChange => 'Appuyez pour modifier';

  // ---------------------------------------------- badges and the date card

  @override
  String get badgeSealed => 'fermé';

  @override
  String get badgeNoDate => 'sans date';

  @override
  String badgeUnit(int days) {
    if (days < 0) return 'retard';
    if (days == 0) return 'auj.';
    return _plural(days, 'jour', 'jours');
  }

  @override
  String get badgeSealedSemantics => 'Le décompte commence à l’ouverture';

  @override
  String badgeSemantics(int days) {
    if (days < 0) return 'Périmé depuis ${_days(-days)}';
    if (days == 0) return 'Dernier jour aujourd’hui';
    return 'Encore ${_days(days)}';
  }

  @override
  String get noDateYet => 'Pas encore de date';

  @override
  String goodUntil(String date) => 'Bon jusqu’au $date';

  @override
  String expiredOn(String date) => 'Périmé depuis le $date';

  @override
  String ownDateDetail(String relative) => 'Votre propre date, $relative';

  @override
  String shopDateOnlyDetail(String relative) =>
      'Seule une date de vente a été trouvée, $relative';

  @override
  String lapsedDetail(String relative) => 'Expiré $relative';

  @override
  String lastGoodDayDetail(String relative) => 'Dernier jour$_colon $relative';

  @override
  String get countsDownOnceOpened => 'Décompte à l’ouverture';

  @override
  String get almostThere => 'Il manque une information';

  @override
  String get addProductionDateToGetDate =>
      'Ajoutez la date de fabrication pour obtenir une date';

  @override
  String get addShelfLifeToGetDate =>
      'Ajoutez la durée de conservation pour obtenir une date';

  @override
  String get scanOrTypeLabel =>
      'Scannez ou saisissez l’étiquette, ou ajoutez une date ci-dessous';

  // ------------------------------------------------------------- home page

  @override
  String get dailyDigest => 'Résumé quotidien';

  @override
  String get history => 'Historique';

  @override
  String get settings => 'Paramètres';

  @override
  String get addItem => 'Ajouter un produit';

  @override
  String get scanALabel => 'Scanner une étiquette';

  @override
  String get scanALabelSubtitle => 'Photographiez les dates sur l’emballage';

  @override
  String get readASavedPhoto => 'Lire une photo enregistrée';

  @override
  String get typeItIn => 'Saisir le texte';

  @override
  String get sectionExpired => 'Périmés';

  @override
  String get sectionToday => 'Dernier jour aujourd’hui';

  @override
  String get sectionTomorrow => 'Demain';

  @override
  String get sectionWithinAWeek => 'Dans la semaine';

  @override
  String get sectionLater => 'Plus tard';

  @override
  String get sectionNeedsADate => 'Date à ajouter';

  @override
  String get notificationsOffNotice =>
      'Les notifications sont désactivées$_colon le résumé quotidien ne peut '
      'pas vous parvenir.';

  @override
  String recoveryNotice(String fileName) =>
      'Votre stock enregistré n’a pas pu être lu, Shelf-life en a donc créé '
      'un nouveau. L’ancien fichier a été conservé sous le nom $fileName.';

  @override
  String get sealed => 'Non ouvert';

  @override
  String get yourOwnDate => 'Votre propre date';

  @override
  String get tapToAddADate => 'Appuyez pour ajouter une date';

  @override
  String get usedUp => 'Utilisé';

  @override
  String get thrownOut => 'Jeté';

  @override
  String itemUsedUp(String name) => '$name marqué comme utilisé';

  @override
  String itemThrownOut(String name) => '$name marqué comme jeté';

  @override
  String get openedToday => 'Ouvert aujourd’hui';

  @override
  String itemMarkedOpened(String name) => '$name marqué comme ouvert';

  @override
  String itemOpenedGoodUntil(String name, String date) =>
      '$name ouvert. Bon jusqu’au $date.';

  @override
  String get digestOff => 'Le résumé quotidien est désactivé';

  @override
  String get digestOffHint =>
      'Activez-le dans les paramètres pour recevoir un message par jour.';

  @override
  String get nothingToReport => 'Rien à signaler pour l’instant';

  @override
  String nothingInHorizon(int days) => days < 2
      ? 'Rien n’arrive à sa date d’ici demain.'
      : 'Rien n’arrive à sa date dans les $days prochains jours.';

  @override
  String nextDigestToday(String clock) =>
      'Prochain résumé aujourd’hui à $clock';

  @override
  String nextDigestTomorrow(String clock) => 'Prochain résumé demain à $clock';

  @override
  String nextDigestOn(CalendarDate day, CalendarDate today, String clock) =>
      'Prochain résumé le ${dateWithWeekday(day, today: today)} à $clock';

  @override
  String get emptyShelfTitle => 'Votre stock est vide';

  @override
  String get emptyShelfBody =>
      'Scannez une étiquette ou saisissez ce qu’elle indique. Shelf-life '
      'réunit toutes ses dates en une seule date limite, et envoie un résumé '
      'par jour avant que quoi que ce soit ne se périme.';

  @override
  String get typeItInInstead => 'Saisir à la main';

  // ----------------------------------------------------------- item editor

  @override
  String get noTextFound =>
      'Aucun texte trouvé. Réessayez plus près des dates, ou saisissez-les.';

  @override
  String get noDatesFound =>
      'Étiquette lue, mais aucune date trouvée. Vérifiez le texte ci-dessous.';

  @override
  String couldNotReadPhoto(String detail) =>
      'Impossible de lire la photo$_colon $detail';

  @override
  String get boughtOnHelp => 'Acheté le';

  @override
  String get openedOnHelp => 'Ouvert le';

  @override
  String get goodUntilHelp => 'Bon jusqu’au';

  @override
  String get giveItAName => 'Donnez-lui un nom';

  @override
  String couldNotSave(String error) => 'Enregistrement impossible$_colon $error';

  @override
  String deleteItemTitle(String name) => 'Supprimer $name$_question';

  @override
  String get deleteItemMessage =>
      'Il sera supprimé définitivement, sans passer par l’historique.';

  @override
  String get discardChangesTitle => 'Abandonner les modifications$_question';

  @override
  String get discardChangesMessage =>
      'Vos modifications de ce produit seront perdues.';

  @override
  String get editItem => 'Modifier le produit';

  @override
  String get markUsedUp => 'Marquer comme utilisé';

  @override
  String get markThrownOut => 'Marquer comme jeté';

  @override
  String get nameLabel => 'Nom';

  @override
  String get nameHint => 'Yaourt grec, crème solaire, sauce soja';

  @override
  String get labelHeading => 'Étiquette';

  @override
  String get labelFieldLabel => 'Ce que dit l’étiquette';

  @override
  String get labelFieldHint =>
      'À consommer de préférence avant le 12/03/2027\nDLC 24/12/2026\n'
      'Après ouverture$_colon 12M';

  @override
  String get scanLabel => 'Scanner';

  @override
  String get fromPhoto => 'Depuis une photo';

  @override
  String get addDateOrShelfLife => 'Ajouter une date ou une durée';

  @override
  String get datesHeading => 'Dates';

  @override
  String get bought => 'Acheté';

  @override
  String get opened => 'Ouvert';

  @override
  String get stillSealed => 'Pas encore ouvert';

  @override
  String openedTapToChange(String date) =>
      '$date. Appuyez sur la date pour la modifier.';

  @override
  String get changeOpeningDate => 'Modifier la date d’ouverture';

  @override
  String get reminderHeading => 'Rappel';

  @override
  String get useMyOwnDate => 'Utiliser ma propre date';

  @override
  String myOwnDate(String date) => 'Ma date$_colon $date';

  @override
  String get ownDateSubtitle =>
      'Remplace les dates de l’étiquette, par exemple après congélation';

  @override
  String get backToLabelDates => 'Revenir aux dates de l’étiquette';

  @override
  String get notesLabel => 'Notes';

  @override
  String addedOn(String date) => 'Ajouté le $date';

  @override
  String get saveItem => 'Enregistrer le produit';

  @override
  String get saveChanges => 'Enregistrer les modifications';

  @override
  String get tapToAddProductionDate =>
      'Appuyez pour ajouter la date de fabrication';

  @override
  String get tapToAddShelfLife =>
      'Appuyez pour indiquer la durée de conservation';

  @override
  String fromTheLabel(String snippet) =>
      'Sur l’étiquette$_colon ${_quote(snippet)}';

  @override
  String get addedByYou => 'Ajouté par vous';

  @override
  String leadDaysTitle(int days) => days == 0
      ? 'Dans le résumé le jour même'
      : 'Dans le résumé dès ${_days(days)} avant';

  @override
  String get appDefault => 'Réglage par défaut';

  @override
  String get justForThisItem => 'Pour ce produit uniquement';

  // ------------------------------------------------------------ rule sheet

  @override
  String get ruleTypePrinted => 'Date imprimée';

  @override
  String get ruleTypeOpening => 'Après ouverture';

  @override
  String get ruleTypeShelfLife => 'Durée de conservation';

  @override
  String get ruleTypePurchase => 'Après l’achat';

  @override
  String get addARule => 'Ajouter une règle';

  @override
  String get editRule => 'Modifier la règle';

  @override
  String get anyDayInMonth => 'N’importe quel jour du mois';

  @override
  String get dateOnLabel => 'Date sur l’étiquette';

  @override
  String get productionDateHelp => 'Date de fabrication';

  @override
  String get keepsOnceOpenedPrompt => 'Durée de conservation après ouverture';

  @override
  String get keepsFromPurchasePrompt =>
      'Durée de conservation à partir de l’achat';

  @override
  String get shelfLifePrompt => 'Durée de conservation (保质期)';

  @override
  String get chooseProductionDate => 'Choisir la date de fabrication';

  @override
  String get productionDateHint => 'Date de fabrication, MFG ou 生产日期';

  @override
  String get addRule => 'Ajouter';

  @override
  String get updateRule => 'Mettre à jour';

  @override
  String get shopDatesNote =>
      'Les dates destinées au magasin ne comptent que si l’étiquette n’a pas '
      'd’autre date.';

  @override
  String get monthOnly => 'Mois seulement';

  @override
  String get monthOnlySubtitle =>
      'Pour les dates comme ${_quote('EXP 03/2027')}, valables jusqu’à la '
      'fin du mois';

  @override
  String get amount => 'Nombre';

  // -------------------------------------------------------------- settings

  @override
  String get languageHeading => 'Langue';

  @override
  String get languageSystemDefault => 'Langue du système';

  @override
  String languageSystemChoice(String nativeName) =>
      'Langue du système ($nativeName)';

  @override
  String get languageNote =>
      'Les étiquettes sont lues dans toutes les langues prises en charge, '
      'quel que soit votre choix.';

  @override
  String languageName(AppLanguage language) => switch (language) {
    AppLanguage.system => 'Langue du système',
    AppLanguage.en => 'Anglais',
    AppLanguage.fr => 'Français',
    AppLanguage.zh => 'Chinois (simplifié)',
    AppLanguage.ja => 'Japonais',
  };

  @override
  String get sendDailyDigest => 'Envoyer un résumé quotidien';

  @override
  String get sendDailyDigestSubtitle =>
      'Un message par jour au plus, et seulement quand un produit approche de '
      'sa date';

  @override
  String get time => 'Heure';

  @override
  String get warnMe => 'Me prévenir';

  @override
  String warnMeSubtitle(int days) => days == 0
      ? 'Le dernier jour seulement'
      : '${_days(days)} avant, et le jour même';

  @override
  String get notificationsBlocked => 'Les notifications sont bloquées';

  @override
  String get notificationsBlockedSubtitle =>
      'Autorisez-les pour recevoir le résumé';

  @override
  String get sendTestDigest => 'Envoyer un résumé de test';

  @override
  String get sendTestDigestSubtitle => 'Envoie maintenant le résumé du jour';

  @override
  String get testDigestSent => 'Résumé de test envoyé';

  @override
  String get readingLabelsHeading => 'Lecture des étiquettes';

  @override
  String get dateOrderExplainer =>
      'Comment lire les dates uniquement chiffrées comme 03/04/2027, où l’une '
      'ou l’autre partie peut être le mois.';

  @override
  String get yourDataHeading => 'Vos données';

  @override
  String get exportBackup => 'Exporter une sauvegarde';

  @override
  String get exportBackupSubtitle =>
      'Enregistrer tous les produits et paramètres dans un seul fichier';

  @override
  String get importBackup => 'Importer une sauvegarde';

  @override
  String get importBackupSubtitle =>
      'Fusionner ou restaurer un fichier de sauvegarde Shelf-life';

  @override
  String historyCount(int count) =>
      '$count ${_plural(count, 'utilisé ou jeté', 'utilisés ou jetés')}';

  @override
  String get aboutHeading => 'À propos';

  @override
  String get staysOnPhone => 'Tout reste sur ce téléphone';

  @override
  String get staysOnPhoneBody =>
      'Pas de compte ni d’accès à Internet. Les étiquettes sont lues sur '
      'l’appareil, et les sauvegardes vont uniquement là où vous les '
      'enregistrez.';

  @override
  String get aboutBody =>
      'La date retenue est la plus proche de toutes les règles de '
      'l’étiquette$_colon dates imprimées, durée après ouverture, et date de '
      'fabrication plus durée de conservation.';

  // ---------------------------------------------------------------- backup

  @override
  String get saveBackupDialogTitle => 'Enregistrer la sauvegarde Shelf-life';

  @override
  String get backupSaved => 'Sauvegarde enregistrée';

  @override
  String couldNotSaveBackup(String error) =>
      'Impossible d’enregistrer la sauvegarde$_colon $error';

  @override
  String get chooseBackupDialogTitle => 'Choisir une sauvegarde Shelf-life';

  @override
  String couldNotOpenFile(String error) =>
      'Impossible d’ouvrir le fichier$_colon $error';

  @override
  String get importBackupTitle => 'Importer la sauvegarde';

  @override
  String get importBackupExplainer =>
      'Fusionner ajoute la sauvegarde à ce qui est ici, en gardant la version '
      'la plus récente de chaque produit présent des deux côtés. Remplacer '
      'échange votre stock et vos paramètres contre ceux de la sauvegarde.';

  @override
  String get replace => 'Remplacer';

  @override
  String get merge => 'Fusionner';

  @override
  String restoredItems(int count) =>
      '${_products(count)} ${_plural(count, 'restauré', 'restaurés')} depuis '
      'la sauvegarde';

  @override
  String mergedItems(int added, int updated) =>
      '${_products(added)} ${_plural(added, 'ajouté', 'ajoutés')}, $updated '
      'mis à jour';

  // ----------------------------------------------------------- digest page

  @override
  String digestExplainer(String time, int leadDays) {
    final window = leadDays == 0 ? '' : ' d’ici ${_days(leadDays)},';
    return 'Un message à $time les jours où un produit arrive à sa date'
        '$window ou a expiré la veille. Rien n’est envoyé les autres jours.';
  }

  @override
  String get digestTurnedOff => 'Le résumé est désactivé';

  @override
  String get turnItOnInSettings => 'Activez-le dans les paramètres.';

  @override
  String get nothingScheduled => 'Rien de prévu';

  @override
  String get couldNotSchedule => 'Impossible de programmer les notifications';

  @override
  String get todaysDigestSent => 'Résumé du jour envoyé';

  @override
  String get sendNow => 'Envoyer maintenant';

  // --------------------------------------------------------------- history

  @override
  String get clearHistory => 'Effacer l’historique';

  @override
  String get clearHistoryTitle => 'Effacer l’historique$_question';

  @override
  String clearHistoryMessage(int count) => count < 2
      ? 'Le produit utilisé ou jeté sera supprimé définitivement.'
      : 'Les $count produits utilisés et jetés seront supprimés '
            'définitivement.';

  @override
  String get historyEmpty =>
      'Les produits marqués comme utilisés ou jetés apparaissent ici.';

  @override
  String historySummary(int used, int thrownOut) =>
      '$used ${_plural(used, 'utilisé', 'utilisés')}, '
      '$thrownOut ${_plural(thrownOut, 'jeté', 'jetés')}';

  @override
  String historyLine({
    required bool used,
    required String date,
    required String spot,
  }) => '${used ? 'Utilisé' : 'Jeté'} le $date · $spot';

  @override
  String backOnShelf(String name) => '$name est remis en stock';

  @override
  String get putBackOnShelf => 'Remettre en stock';

  @override
  String get deleteForGood => 'Supprimer définitivement';

  // ---------------------------------------------------- digest notification

  @override
  String expiresToday(String name) => '$name expire aujourd’hui';

  @override
  String countExpireToday(int count) =>
      '${_products(count)} ${_plural(count, 'expire', 'expirent')} '
      'aujourd’hui';

  @override
  String expiresRelative(String name, String relative) =>
      '$name expire $relative';

  @override
  String countExpireSoon(int count) =>
      '${_products(count)} ${_plural(count, 'expire', 'expirent')} bientôt';

  @override
  String expiredYesterday(String name) => '$name a expiré hier';

  @override
  String countExpiredYesterday(int count) =>
      '${_products(count)} ${_plural(count, 'a', 'ont')} expiré hier';

  @override
  String get summaryExpired => 'Expiré';

  @override
  String summaryGroup(String label, List<String> names) =>
      '$label$_colon ${names.join(', ')}';

  @override
  String alreadyExpired(int count) =>
      '$count ${_plural(count, 'déjà expiré', 'déjà expirés')}';

  @override
  String get lineExpiredYesterday => 'Expiré hier';

  @override
  String moreAlreadyExpired(int count) =>
      '$count ${_plural(count, 'autre déjà expiré', 'autres déjà expirés')} '
      '– vérifiez votre stock';

  @override
  String testDigestNothingTitle(int leadDays) {
    if (leadDays == 0) return 'Rien n’expire aujourd’hui';
    if (leadDays == 1) return 'Rien n’expire d’ici demain';
    return 'Rien n’expire dans les $leadDays prochains jours';
  }

  @override
  String get testDigestNothingBody =>
      'Shelf-life vous préviendra quand un produit approchera de sa date.';

  @override
  String get digestChannelDescription =>
      'Un message par jour avec ce qui va bientôt expirer.';
}
