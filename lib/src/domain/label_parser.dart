import 'calendar_date.dart';
import 'label_rule.dart';
import 'settings.dart';

/// What [LabelParser] found in a piece of label text.
class LabelParseResult {
  const LabelParseResult({
    this.rules = const [],
    this.notes = const [],
    this.openedOn,
    this.purchasedOn,
  });

  final List<LabelRule> rules;

  /// Assumptions the parser made, for the editor to show in the user's
  /// language.
  final List<ParseNote> notes;

  /// From text such as "opened 20/12".
  final CalendarDate? openedOn;

  /// From text such as "bought 18/12".
  final CalendarDate? purchasedOn;

  bool get isEmpty => rules.isEmpty && openedOn == null && purchasedOn == null;
}

/// What a [ParseNote] is about.
enum ParseNoteKind {
  /// An all-number date read with the date order setting. [ParseNote.date]
  /// is how it was read.
  ambiguousDate,

  /// A date printed without a year. [ParseNote.date] has the year assumed.
  yearAssumed,

  /// A lone heading paired with a date printed away from it.
  /// [ParseNote.heading] is the heading and [ParseNote.quote] the date.
  headingMatched,

  /// A stray date taken as the production date.
  productionDateTaken,

  /// A shelf life with no production date to count from.
  /// [ParseNote.duration] is the shelf life.
  shelfLifeWithoutProductionDate,

  /// A production date with no shelf life.
  productionDateWithoutShelfLife,

  /// A duration with no wording, assumed to count from opening.
  assumedAfterOpening,

  /// A date with no wording, read as a best-before date.
  readAsBestBefore,

  /// A second unlabelled date, ignored as a likely production date.
  ignoredProductionDate,
}

/// An assumption the parser made. It is kept as data rather than text so
/// that the editor can word it in whichever language the app is shown in.
class ParseNote {
  const ParseNote(
    this.kind, {
    this.quote = '',
    this.heading = '',
    this.date,
    this.duration,
  });

  final ParseNoteKind kind;

  /// The label text the note is about, as printed.
  final String quote;

  /// For [ParseNoteKind.headingMatched], the heading paired with [quote].
  final String heading;

  /// How the parser read [quote], where that matters.
  final CalendarDate? date;

  /// The duration the note is about, where there is one.
  final ShelfDuration? duration;

  @override
  bool operator ==(Object other) =>
      other is ParseNote &&
      other.kind == kind &&
      other.quote == quote &&
      other.heading == heading &&
      other.date == date &&
      other.duration == duration;

  @override
  int get hashCode => Object.hash(kind, quote, heading, date, duration);

  @override
  String toString() => 'ParseNote(${kind.name}, "$quote")';
}

/// Reads free label text, typed or from OCR, into [LabelRule]s.
///
/// It finds three kinds of token (label wording, dates and durations), then
/// ties each date and duration to the wording that governs it:
/// "Best before 28.12.2026" is a printed date, "once opened use within
/// 3 days" counts from opening, and "生产日期 2026-06-01 保质期 12个月" is a
/// production date plus a shelf life.
abstract final class LabelParser {
  static LabelParseResult parse(
    String text, {
    required CalendarDate today,
    DateOrder order = DateOrder.dayFirst,
  }) => _Scan(text, today, order).run();

  /// Lower-cases Latin letters, folds full-width and CJK punctuation to
  /// ASCII, and fixes the letter O read in place of a zero between digits.
  /// The result always has the same length as [input], so positions found
  /// in it also index the original text.
  static String normalize(String input) {
    final units = List<int>.of(input.codeUnits);
    for (var i = 0; i < units.length; i++) {
      var c = units[i];
      if (c >= 0xFF01 && c <= 0xFF5E) {
        c -= 0xFEE0;
      } else if (c == 0x3000 || c == 0x00A0 || c == 0x2009 || c == 0x202F) {
        c = 0x20;
      } else if (c == 0x09) {
        c = 0x20;
      } else if (c == 0x0D) {
        c = 0x0A;
      } else if (c == 0x3002 || c == 0xFF61) {
        c = 0x2E;
      } else if (c == 0x3001) {
        c = 0x2C;
      } else if ((c >= 0x2010 && c <= 0x2015) || c == 0x2212) {
        c = 0x2D;
      } else if (c == 0x2018 || c == 0x2019 || c == 0x00B4) {
        c = 0x27;
      }
      if ((c >= 0x41 && c <= 0x5A) || (c >= 0xC0 && c <= 0xDE && c != 0xD7)) {
        c += 0x20;
      }
      units[i] = c;
    }
    bool isSeparator(int c) => c == 0x2F || c == 0x2E || c == 0x2D;
    for (var i = 1; i < units.length - 1; i++) {
      if (units[i] != 0x6F) continue;
      final previous = units[i - 1];
      final next = units[i + 1];
      if ((_isDigitUnit(previous) && (_isDigitUnit(next) || isSeparator(next))) ||
          (isSeparator(previous) && _isDigitUnit(next))) {
        units[i] = 0x30;
      }
    }
    return String.fromCharCodes(units);
  }
}

bool _isDigitUnit(int c) => c >= 0x30 && c <= 0x39;

bool _isLetterUnit(int c) =>
    (c >= 0x61 && c <= 0x7A) ||
    (c >= 0x41 && c <= 0x5A) ||
    (c >= 0xC0 && c <= 0xFF && c != 0xD7 && c != 0xF7);

enum _Kw {
  useBy,
  bestBefore,
  bestBeforeEnd,
  expires,
  sellBy,
  displayUntil,
  freezeBy,
  produced,
  shelfLife,
  opened,
  purchased,
  ignore,
}

class _KeywordDef {
  const _KeywordDef(
    this.phrase,
    this.kind, {
    this.dates = true,
    this.prefix = true,
    this.suffix = false,
  });

  /// Lower-case, as it appears in normalized text.
  final String phrase;
  final _Kw kind;

  /// Can name the date that follows it.
  final bool dates;

  /// Can govern a duration that follows it ("once opened ... 3 days").
  final bool prefix;

  /// Can govern a duration just before it ("3 days of opening").
  final bool suffix;
}

const _o = _Kw.opened;
const _p = _Kw.purchased;
const _m = _Kw.produced;

const List<_KeywordDef> _keywordDefs = [
  // English: use by
  _KeywordDef('use by', _Kw.useBy),
  _KeywordDef('use-by', _Kw.useBy),
  _KeywordDef('useby', _Kw.useBy),
  _KeywordDef('use before', _Kw.useBy),
  _KeywordDef('use until', _Kw.useBy),
  _KeywordDef('consume by', _Kw.useBy),
  _KeywordDef('consume before', _Kw.useBy),
  _KeywordDef('eat by', _Kw.useBy),
  _KeywordDef('eat before', _Kw.useBy),
  // English: best before
  _KeywordDef('best before end of', _Kw.bestBeforeEnd),
  _KeywordDef('best before end', _Kw.bestBeforeEnd),
  _KeywordDef('bbe', _Kw.bestBeforeEnd),
  _KeywordDef('best before', _Kw.bestBefore),
  _KeywordDef('best-before', _Kw.bestBefore),
  _KeywordDef('best by', _Kw.bestBefore),
  _KeywordDef('best if used by', _Kw.bestBefore),
  _KeywordDef('best if used before', _Kw.bestBefore),
  _KeywordDef('best when used by', _Kw.bestBefore),
  _KeywordDef('best quality by', _Kw.bestBefore),
  _KeywordDef('enjoy by', _Kw.bestBefore),
  _KeywordDef('enjoy before', _Kw.bestBefore),
  _KeywordDef('drink by', _Kw.bestBefore),
  _KeywordDef('bb/ma', _Kw.bestBefore),
  _KeywordDef('b/b', _Kw.bestBefore),
  _KeywordDef('bbd', _Kw.bestBefore),
  _KeywordDef('bb', _Kw.bestBefore),
  // English: expiry
  _KeywordDef('expiration date', _Kw.expires),
  _KeywordDef('expiry date', _Kw.expires),
  _KeywordDef('exp. date', _Kw.expires),
  _KeywordDef('exp date', _Kw.expires),
  _KeywordDef('expiration', _Kw.expires),
  _KeywordDef('expiry', _Kw.expires),
  _KeywordDef('expires', _Kw.expires),
  _KeywordDef('expire', _Kw.expires),
  _KeywordDef('exp', _Kw.expires),
  _KeywordDef('valid until', _Kw.expires),
  _KeywordDef('valid through', _Kw.expires),
  _KeywordDef('valid thru', _Kw.expires),
  _KeywordDef('good until', _Kw.expires),
  _KeywordDef('good thru', _Kw.expires),
  // English: retail and freezing
  _KeywordDef('sell by', _Kw.sellBy),
  _KeywordDef('sell-by', _Kw.sellBy),
  _KeywordDef('sell before', _Kw.sellBy),
  _KeywordDef('display until', _Kw.displayUntil),
  _KeywordDef('display till', _Kw.displayUntil),
  _KeywordDef('display by', _Kw.displayUntil),
  _KeywordDef('freeze by', _Kw.freezeBy),
  _KeywordDef('freeze before', _Kw.freezeBy),
  // English: production
  _KeywordDef('produced in', _Kw.ignore),
  _KeywordDef('produced for', _Kw.ignore),
  _KeywordDef('produced by', _Kw.ignore),
  _KeywordDef('packed in', _Kw.ignore),
  _KeywordDef('packed for', _Kw.ignore),
  _KeywordDef('packed by', _Kw.ignore),
  _KeywordDef('packed at', _Kw.ignore),
  _KeywordDef('made in', _Kw.ignore),
  _KeywordDef('made for', _Kw.ignore),
  _KeywordDef('made by', _Kw.ignore),
  _KeywordDef('manufactured in', _Kw.ignore),
  _KeywordDef('manufactured for', _Kw.ignore),
  _KeywordDef('manufactured by', _Kw.ignore),
  _KeywordDef('from the date of manufacture', _m, dates: false, prefix: false, suffix: true),
  _KeywordDef('from date of manufacture', _m, dates: false, prefix: false, suffix: true),
  _KeywordDef('from the date of production', _m, dates: false, prefix: false, suffix: true),
  _KeywordDef('from date of production', _m, dates: false, prefix: false, suffix: true),
  _KeywordDef('from the production date', _m, dates: false, prefix: false, suffix: true),
  _KeywordDef('from manufacture', _m, dates: false, prefix: false, suffix: true),
  _KeywordDef('from production', _m, dates: false, prefix: false, suffix: true),
  _KeywordDef('of manufacture', _m, dates: false, prefix: false, suffix: true),
  _KeywordDef('of production', _m, dates: false, prefix: false, suffix: true),
  _KeywordDef('after manufacture', _m, dates: false, prefix: false, suffix: true),
  _KeywordDef('after production', _m, dates: false, prefix: false, suffix: true),
  _KeywordDef('from packing', _m, dates: false, prefix: false, suffix: true),
  _KeywordDef('date of manufacture', _m),
  _KeywordDef('date of production', _m),
  _KeywordDef('manufacturing date', _m),
  _KeywordDef('manufacture date', _m),
  _KeywordDef('manufactured on', _m),
  _KeywordDef('manufactured', _m),
  _KeywordDef('production date', _m),
  _KeywordDef('produced on', _m),
  _KeywordDef('produced', _m),
  _KeywordDef('packed on', _m),
  _KeywordDef('packing date', _m),
  _KeywordDef('pack date', _m),
  _KeywordDef('date packed', _m),
  _KeywordDef('packaged on', _m),
  _KeywordDef('packed', _m),
  _KeywordDef('made on', _m),
  _KeywordDef('baked on', _m),
  _KeywordDef('mfg date', _m),
  _KeywordDef('mfd date', _m),
  _KeywordDef('prod date', _m),
  _KeywordDef('mfg', _m),
  _KeywordDef('mfd', _m),
  _KeywordDef('prod', _m),
  _KeywordDef('pkd', _m),
  // English: shelf life
  _KeywordDef('shelf life', _Kw.shelfLife),
  _KeywordDef('shelf-life', _Kw.shelfLife),
  _KeywordDef('shelflife', _Kw.shelfLife),
  _KeywordDef('best within', _Kw.shelfLife),
  // English: opening
  _KeywordDef('after first opening', _o, dates: false, suffix: true),
  _KeywordDef('from first opening', _o, dates: false, prefix: false, suffix: true),
  _KeywordDef('period after opening', _o, dates: false),
  _KeywordDef('after being opened', _o, dates: false, suffix: true),
  _KeywordDef('of being opened', _o, dates: false, prefix: false, suffix: true),
  _KeywordDef('once opened', _o, dates: false, suffix: true),
  _KeywordDef('after opening', _o, dates: false, suffix: true),
  _KeywordDef('when opened', _o, dates: false, suffix: true),
  _KeywordDef('upon opening', _o, dates: false, suffix: true),
  _KeywordDef('on opening', _o, dates: false, suffix: true),
  _KeywordDef('once open', _o, dates: false, suffix: true),
  _KeywordDef('of opening', _o, dates: false, prefix: false, suffix: true),
  _KeywordDef('from opening', _o, dates: false, prefix: false, suffix: true),
  _KeywordDef('date opened', _o),
  _KeywordDef('opened on', _o),
  _KeywordDef('opened', _o),
  _KeywordDef('open', _o, dates: false),
  _KeywordDef('pao', _o, dates: false),
  // English: purchase
  _KeywordDef('from the date of purchase', _p, dates: false, prefix: false, suffix: true),
  _KeywordDef('from date of purchase', _p, dates: false, prefix: false, suffix: true),
  _KeywordDef('of purchase', _p, dates: false, prefix: false, suffix: true),
  _KeywordDef('from purchase', _p, dates: false, prefix: false, suffix: true),
  _KeywordDef('of buying', _p, dates: false, prefix: false, suffix: true),
  _KeywordDef('after purchase', _p, dates: false, suffix: true),
  _KeywordDef('after buying', _p, dates: false, suffix: true),
  _KeywordDef('date purchased', _p),
  _KeywordDef('purchased on', _p),
  _KeywordDef('purchased', _p),
  _KeywordDef('bought on', _p),
  _KeywordDef('bought', _p),
  _KeywordDef('keeps for', _p, dates: false),
  _KeywordDef('keeps', _p, dates: false),
  _KeywordDef('keep for', _p, dates: false),
  _KeywordDef('lasts for', _p, dates: false),
  _KeywordDef('lasts', _p, dates: false),
  _KeywordDef('good for', _p, dates: false),
  // French
  _KeywordDef("à consommer jusqu'au", _Kw.useBy),
  _KeywordDef("a consommer jusqu'au", _Kw.useBy),
  _KeywordDef('date limite de consommation', _Kw.useBy),
  _KeywordDef('dlc', _Kw.useBy),
  _KeywordDef('à consommer de préférence avant fin', _Kw.bestBeforeEnd),
  _KeywordDef('a consommer de preference avant fin', _Kw.bestBeforeEnd),
  _KeywordDef('à consommer de préférence avant', _Kw.bestBefore),
  _KeywordDef('a consommer de preference avant', _Kw.bestBefore),
  _KeywordDef('meilleur avant', _Kw.bestBefore),
  _KeywordDef('dluo', _Kw.bestBefore),
  _KeywordDef('ddm', _Kw.bestBefore),
  _KeywordDef('après ouverture', _o, dates: false, suffix: true),
  _KeywordDef('apres ouverture', _o, dates: false, suffix: true),
  _KeywordDef('une fois ouvert', _o, dates: false, suffix: true),
  _KeywordDef('date de fabrication', _m),
  _KeywordDef('fabriqué le', _m),
  // German
  _KeywordDef('zu verbrauchen bis', _Kw.useBy),
  _KeywordDef('verbrauchsdatum', _Kw.useBy),
  _KeywordDef('mindestens haltbar bis ende', _Kw.bestBeforeEnd),
  _KeywordDef('mindestens haltbar bis', _Kw.bestBefore),
  _KeywordDef('haltbar bis', _Kw.bestBefore),
  _KeywordDef('mhd', _Kw.bestBefore),
  _KeywordDef('verwendbar bis', _Kw.expires),
  _KeywordDef('verw. bis', _Kw.expires),
  _KeywordDef('nach dem öffnen', _o, dates: false, suffix: true),
  _KeywordDef('nach öffnen', _o, dates: false, suffix: true),
  _KeywordDef('nach anbruch', _o, dates: false, suffix: true),
  _KeywordDef('herstellungsdatum', _m),
  _KeywordDef('hergestellt am', _m),
  // Spanish
  _KeywordDef('consumir preferentemente antes del fin de', _Kw.bestBeforeEnd),
  _KeywordDef('consumir preferentemente antes del', _Kw.bestBefore),
  _KeywordDef('consumir preferentemente antes de', _Kw.bestBefore),
  _KeywordDef('consumir preferentemente antes', _Kw.bestBefore),
  _KeywordDef('fecha de caducidad', _Kw.useBy),
  _KeywordDef('caducidad', _Kw.useBy),
  _KeywordDef('consumir antes del', _Kw.useBy),
  _KeywordDef('consumir antes de', _Kw.useBy),
  _KeywordDef('fecha de vencimiento', _Kw.expires),
  _KeywordDef('vence', _Kw.expires),
  _KeywordDef('vto', _Kw.expires),
  _KeywordDef('fabricado en', _Kw.ignore),
  _KeywordDef('fecha de fabricación', _m),
  _KeywordDef('fecha de fabricacion', _m),
  _KeywordDef('una vez abierto', _o, dates: false, suffix: true),
  _KeywordDef('tras la apertura', _o, dates: false, suffix: true),
  _KeywordDef('después de abrir', _o, dates: false, suffix: true),
  _KeywordDef('despues de abrir', _o, dates: false, suffix: true),
  // Italian
  _KeywordDef('da consumarsi preferibilmente entro fine', _Kw.bestBeforeEnd),
  _KeywordDef('da consumarsi preferibilmente entro il', _Kw.bestBefore),
  _KeywordDef('da consumarsi preferibilmente entro', _Kw.bestBefore),
  _KeywordDef('da consumarsi entro il', _Kw.useBy),
  _KeywordDef('da consumarsi entro', _Kw.useBy),
  _KeywordDef('scadenza', _Kw.expires),
  _KeywordDef('scad', _Kw.expires),
  _KeywordDef("dopo l'apertura", _o, dates: false, suffix: true),
  _KeywordDef('una volta aperto', _o, dates: false, suffix: true),
  _KeywordDef('data di produzione', _m),
  _KeywordDef('prodotto il', _m),
  // Dutch
  _KeywordDef('te gebruiken tot', _Kw.useBy),
  _KeywordDef('tgt', _Kw.useBy),
  _KeywordDef('ten minste houdbaar tot einde', _Kw.bestBeforeEnd),
  _KeywordDef('ten minste houdbaar tot', _Kw.bestBefore),
  _KeywordDef('tht', _Kw.bestBefore),
  _KeywordDef('na opening', _o, dates: false, suffix: true),
  _KeywordDef('na openen', _o, dates: false, suffix: true),
  _KeywordDef('productiedatum', _m),
  // Portuguese
  _KeywordDef('consumir de preferência antes de', _Kw.bestBefore),
  _KeywordDef('consumir de preferencia antes de', _Kw.bestBefore),
  _KeywordDef('consumir até', _Kw.useBy),
  _KeywordDef('consumir ate', _Kw.useBy),
  _KeywordDef('validade', _Kw.expires),
  _KeywordDef('após abertura', _o, dates: false, suffix: true),
  _KeywordDef('apos abertura', _o, dates: false, suffix: true),
  _KeywordDef('data de fabricação', _m),
  _KeywordDef('data de fabrico', _m),
  // Chinese, Japanese and Korean
  _KeywordDef('保质期至', _Kw.bestBefore),
  _KeywordDef('保質期至', _Kw.bestBefore),
  _KeywordDef('保质期到', _Kw.bestBefore),
  _KeywordDef('保质期截止', _Kw.bestBefore),
  _KeywordDef('最佳食用日期', _Kw.bestBefore),
  _KeywordDef('最佳食用期', _Kw.bestBefore),
  _KeywordDef('最佳赏味期限', _Kw.bestBefore),
  _KeywordDef('最佳赏味期', _Kw.bestBefore),
  _KeywordDef('最佳品质期至', _Kw.bestBefore),
  _KeywordDef('此日期前最佳', _Kw.bestBefore),
  _KeywordDef('赏味期限', _Kw.bestBefore),
  _KeywordDef('賞味期限', _Kw.bestBefore),
  _KeywordDef('有效期至', _Kw.expires),
  _KeywordDef('有效期到', _Kw.expires),
  _KeywordDef('有效日期', _Kw.expires),
  _KeywordDef('有效期限', _Kw.expires),
  _KeywordDef('失效日期', _Kw.expires),
  _KeywordDef('到期日期', _Kw.expires),
  _KeywordDef('到期日', _Kw.expires),
  _KeywordDef('截止日期', _Kw.expires),
  _KeywordDef('限期使用日期', _Kw.expires),
  _KeywordDef('使用期限', _Kw.expires),
  _KeywordDef('有効期限', _Kw.expires),
  _KeywordDef('유통기한', _Kw.expires),
  _KeywordDef('有效期', _Kw.expires),
  _KeywordDef('消费期限', _Kw.useBy),
  _KeywordDef('消費期限', _Kw.useBy),
  _KeywordDef('食用期限', _Kw.useBy),
  _KeywordDef('소비기한', _Kw.useBy),
  _KeywordDef('自生产之日起', _m, dates: false),
  _KeywordDef('生产之日起', _m, dates: false),
  _KeywordDef('自生产日期起', _m, dates: false),
  _KeywordDef('从生产日期起', _m, dates: false),
  _KeywordDef('生产日期', _m),
  _KeywordDef('生產日期', _m),
  _KeywordDef('制造日期', _m),
  _KeywordDef('製造日期', _m),
  _KeywordDef('製造年月日', _m),
  _KeywordDef('包装日期', _m),
  _KeywordDef('包裝日期', _m),
  _KeywordDef('灌装日期', _m),
  _KeywordDef('分装日期', _m),
  _KeywordDef('出厂日期', _m),
  _KeywordDef('加工日期', _m),
  _KeywordDef('生产日', _m),
  _KeywordDef('제조일자', _m),
  _KeywordDef('제조일', _m),
  _KeywordDef('保质期', _Kw.shelfLife),
  _KeywordDef('保質期', _Kw.shelfLife),
  _KeywordDef('质保期', _Kw.shelfLife),
  _KeywordDef('保存期限', _Kw.shelfLife),
  _KeywordDef('保存期', _Kw.shelfLife),
  _KeywordDef('保鲜期', _Kw.shelfLife),
  _KeywordDef('开封后', _o, dates: false),
  _KeywordDef('開封後', _o, dates: false),
  _KeywordDef('开启后', _o, dates: false),
  _KeywordDef('開啟後', _o, dates: false),
  _KeywordDef('开盖后', _o, dates: false),
  _KeywordDef('開蓋後', _o, dates: false),
  _KeywordDef('开瓶后', _o, dates: false),
  _KeywordDef('開瓶後', _o, dates: false),
  _KeywordDef('开袋后', _o, dates: false),
  _KeywordDef('開袋後', _o, dates: false),
  _KeywordDef('开罐后', _o, dates: false),
  _KeywordDef('拆封后', _o, dates: false),
  _KeywordDef('拆封後', _o, dates: false),
  _KeywordDef('启封后', _o, dates: false),
  _KeywordDef('开封', _o, dates: false),
  _KeywordDef('開封', _o, dates: false),
  _KeywordDef('개봉 후', _o, dates: false),
  _KeywordDef('개봉후', _o, dates: false),
  _KeywordDef('개봉', _o, dates: false),
  _KeywordDef('自购买之日起', _p, dates: false),
  _KeywordDef('购买之日起', _p, dates: false),
  _KeywordDef('购买后', _p, dates: false),
  _KeywordDef('購買後', _p, dates: false),
];

/// Keyword patterns, longest phrase first so "best before end" wins over
/// "best before". Spaces in a phrase match any run of whitespace, since OCR
/// often splits wording across lines.
final List<(_KeywordDef, RegExp, bool)> _keywordPatterns = () {
  final defs = List<_KeywordDef>.of(_keywordDefs)
    ..sort((a, b) => b.phrase.length.compareTo(a.phrase.length));
  return [
    for (final def in defs)
      (
        def,
        RegExp(RegExp.escape(def.phrase).replaceAll(' ', r'\s+')),
        def.phrase.codeUnits.every((c) => c < 0x250),
      ),
  ];
}();

const Map<String, int> _monthWords = {
  'jan': 1, 'january': 1, 'janv': 1, 'janvier': 1, 'januar': 1, 'jänner': 1,
  'enero': 1, 'ene': 1, 'gennaio': 1, 'janeiro': 1, 'januari': 1,
  'feb': 2, 'february': 2, 'febr': 2, 'fev': 2, 'fevr': 2, 'févr': 2,
  'février': 2, 'fevrier': 2, 'februar': 2, 'febrero': 2, 'febbraio': 2,
  'fevereiro': 2, 'februari': 2,
  'mar': 3, 'march': 3, 'mars': 3, 'märz': 3, 'maerz': 3, 'mrz': 3,
  'marzo': 3, 'março': 3, 'marco': 3, 'maart': 3, 'mrt': 3,
  'apr': 4, 'april': 4, 'avr': 4, 'avril': 4, 'abr': 4, 'abril': 4,
  'aprile': 4,
  'may': 5, 'mai': 5, 'mayo': 5, 'maggio': 5, 'mag': 5, 'maio': 5, 'mei': 5,
  'jun': 6, 'june': 6, 'juin': 6, 'juni': 6, 'junio': 6, 'giugno': 6,
  'giu': 6, 'junho': 6,
  'jul': 7, 'july': 7, 'juil': 7, 'juillet': 7, 'juli': 7, 'julio': 7,
  'luglio': 7, 'lug': 7, 'julho': 7,
  'aug': 8, 'august': 8, 'août': 8, 'aout': 8, 'agosto': 8, 'augustus': 8,
  'sep': 9, 'sept': 9, 'september': 9, 'septembre': 9, 'septiembre': 9,
  'setiembre': 9, 'settembre': 9, 'setembro': 9,
  'oct': 10, 'october': 10, 'octobre': 10, 'okt': 10, 'oktober': 10,
  'octubre': 10, 'ottobre': 10, 'ott': 10, 'outubro': 10,
  'nov': 11, 'november': 11, 'novembre': 11, 'noviembre': 11,
  'novembro': 11,
  'dec': 12, 'december': 12, 'déc': 12, 'décembre': 12, 'decembre': 12,
  'dez': 12, 'dezember': 12, 'diciembre': 12, 'dic': 12, 'dicembre': 12,
  'dezembro': 12,
};

const String _mon = r'([a-z\u00e0-\u00ff]{3,10})';
const String _notLetterBefore = r'(?<![a-z\u00e0-\u00ff])';
const String _ord = r'(?:st|nd|rd|th|er)?';

// Full dates, tried before durations.
final RegExp _dayMonYear = RegExp(
  '(?<!\\d)(\\d{1,2})$_ord[\\s./-]*$_mon\\.?[\\s.,/-]*(20\\d{2}|\\d{2})(?!\\d)',
);
final RegExp _monDayYear = RegExp(
  '$_notLetterBefore$_mon\\.?[\\s./-]*(\\d{1,2})$_ord[\\s,./-]+(20\\d{2}|\\d{2})(?!\\d)',
);
final RegExp _monYear4 = RegExp(
  '$_notLetterBefore$_mon\\.?[\\s./-]*(20\\d{2})(?!\\d)',
);
final RegExp _isoDate = RegExp(
  r'(?<!\d)(20\d{2})\s*(?:[./-]|年)\s*(\d{1,2})\s*(?:[./-]|月)\s*(\d{1,2})(?:\s*日)?(?!\d)',
);
final RegExp _isoDateSpaced = RegExp(r'(?<!\d)(20\d{2}) (\d{1,2}) (\d{1,2})(?!\d)');
final RegExp _compactDate = RegExp(r'(?<![\da-z])(20\d{2})(\d{2})(\d{2})(?!\d)');
final RegExp _numericYear4 = RegExp(
  r'(?<!\d)(\d{1,2})\s*([./-])\s*(\d{1,2})\s*\2\s*(20\d{2})(?!\d)',
);
final RegExp _numericYear4Spaced = RegExp(r'(?<!\d)(\d{1,2}) (\d{1,2}) (20\d{2})(?!\d)');
final RegExp _numericYear2 = RegExp(
  r'(?<![\d./-])(\d{1,2})([./-])(\d{1,2})\2(\d{2})(?![\d./-])',
);
final RegExp _yearMonth = RegExp(
  r'(?<!\d)(20\d{2})\s*(?:[./-]|年)\s*(\d{1,2})(?:\s*月)?(?![\d./-])',
);
final RegExp _monthYear = RegExp(r'(?<![\d./-])(\d{1,2})\s*[./-]\s*(20\d{2})(?!\d)');
final RegExp _cjkMonthDay = RegExp(r'(?<!\d)(\d{1,2})\s*月\s*(\d{1,2})\s*日');

// Partial dates, tried after durations so "may 2 days" stays a duration.
final RegExp _monNumber = RegExp(
  '$_notLetterBefore$_mon\\.?[\\s./-]*(\\d{1,2})$_ord(?!\\d)',
);
final RegExp _dayMon = RegExp(
  '(?<!\\d)(\\d{1,2})$_ord[\\s./-]*$_mon\\.?(?![a-z\\u00e0-\\u00ff])',
);
final RegExp _twoPart = RegExp(
  r'(?<![\d./-])(\d{1,2}) ?([./-]) ?(\d{1,2})(?!\d)(?!\s*[./-]\s*\d)',
);

const String _cjkNumber = r'(\d{1,3}|[一二两三四五六七八九十]{1,3})';
final RegExp _durationWords = RegExp(
  r'(?<![\d.])(\d{1,3})(?:\s*(?:-|to|~|or)\s*(\d{1,3}))?\s*-?\s*'
  r'(days?|weeks?|wks?|months?|mos?|mths?|years?|yrs?|hours?|hrs?)(?![a-z])',
);
final RegExp _durationSpelled = RegExp(
  r'(?<![a-z])(one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|a|an)\s+'
  r'(days?|weeks?|months?|years?|hours?)(?![a-z])',
);
final RegExp _durationShort = RegExp(r'(?<![\d.:])(\d{1,3}) ?(d|w|m|y|h)(?![a-z\d])');
final RegExp _durationCjk = RegExp(
  '(?<!\\d)$_cjkNumber(?:\\s*(?:-|~|至|到)\\s*$_cjkNumber)?\\s*'
  '(个月|個月|か月|ヶ月|カ月|ヵ月|개월|个小时|小时|小時|週間|星期|天|日|일|周|週|주|月|年|년)',
);

final RegExp _unitAfter = RegExp(
  r'^\s*(kg|g|mg|ml|l|cl|dl|oz|lbs?|cups?|tbsp|tsp|pcs?|x|%|days?|weeks?|months?|years?|hours?|hrs?|h|d|m|y|w)(?![a-z])'
  r'|^\s*(天|日|周|个月|個月|月|年|小时)',
);
final RegExp _tightGap = RegExp(r'^\s*(?:on|date)?\s*[:\-]?\s*$');

class _KeywordHit {
  _KeywordHit(this.start, this.end, this.def);

  final int start;
  final int end;
  final _KeywordDef def;
}

class _DateHit {
  _DateHit({
    required this.start,
    required this.end,
    required this.date,
    this.precision = DatePrecision.day,
    this.yearInferred = false,
    this.ambiguous = false,
    this.monthYear,
  });

  final int start;
  final int end;

  /// For month precision, the first of the month.
  final CalendarDate date;
  final DatePrecision precision;
  final bool yearInferred;

  /// Both day-first and month-first readings were possible.
  final bool ambiguous;

  /// The month/year reading of "12/27" or "DEC 26", used after EXP and
  /// "best before end".
  final CalendarDate? monthYear;
}

class _DurationHit {
  _DurationHit(this.start, this.end, this.duration);

  final int start;
  final int end;
  final ShelfDuration duration;
}

enum _Context { opening, purchase, shelfLife }

class _Scan {
  _Scan(this.original, this.today, this.order)
    : norm = LabelParser.normalize(original),
      _taken = List<bool>.filled(original.length, false);

  final String original;
  final String norm;
  final CalendarDate today;
  final DateOrder order;
  final List<bool> _taken;

  final List<_KeywordHit> keywords = [];
  final List<_DateHit> dates = [];
  final List<_DurationHit> durations = [];
  final List<ParseNote> notes = [];

  LabelParseResult run() {
    if (norm.trim().isEmpty) return const LabelParseResult();
    _findKeywords();
    _findFullDates();
    _findDurations();
    _findPartialDates();
    keywords.sort((a, b) => a.start.compareTo(b.start));
    dates.sort((a, b) => a.start.compareTo(b.start));
    durations.sort((a, b) => a.start.compareTo(b.start));
    return _assemble();
  }

  // ---------------------------------------------------------------- scanning

  bool _isFree(int start, int end) {
    for (var i = start; i < end; i++) {
      if (_taken[i]) return false;
    }
    return true;
  }

  void _take(int start, int end) {
    for (var i = start; i < end; i++) {
      _taken[i] = true;
    }
  }

  /// Runs [pattern] over the text, offering each match to [accept]. A
  /// rejected match is retried one character later, so a false start such
  /// as "3 days 28 dec 2026" cannot hide the real date after it.
  void _scanPattern(RegExp pattern, bool Function(RegExpMatch match) accept) {
    var position = 0;
    while (position < norm.length) {
      final iterator = pattern.allMatches(norm, position).iterator;
      if (!iterator.moveNext()) return;
      final match = iterator.current;
      final accepted = _isFree(match.start, match.end) && accept(match);
      position = accepted && match.end > match.start
          ? match.end
          : match.start + 1;
    }
  }

  void _findKeywords() {
    for (final (def, pattern, latin) in _keywordPatterns) {
      for (final match in pattern.allMatches(norm)) {
        if (!_isFree(match.start, match.end)) continue;
        if (latin && !_hasWordBoundaries(match.start, match.end)) continue;
        _take(match.start, match.end);
        if (def.kind != _Kw.ignore) {
          keywords.add(_KeywordHit(match.start, match.end, def));
        }
      }
    }
  }

  /// Latin keywords must start a word. They may run straight into digits,
  /// as in "EXP12/2027", but not into more letters, as in "export".
  bool _hasWordBoundaries(int start, int end) {
    if (start > 0) {
      final before = norm.codeUnitAt(start - 1);
      if (_isLetterUnit(before) || _isDigitUnit(before)) return false;
    }
    if (end < norm.length && _isLetterUnit(norm.codeUnitAt(end))) {
      final last = norm.codeUnitAt(end - 1);
      if (_isLetterUnit(last)) return false;
    }
    return true;
  }

  int _year(String digits) =>
      digits.length == 2 ? 2000 + int.parse(digits) : int.parse(digits);

  bool _plausible(CalendarDate date) =>
      date.year >= today.year - 10 && date.year <= today.year + 15;

  bool _addDate(
    RegExpMatch match,
    CalendarDate? date, {
    DatePrecision precision = DatePrecision.day,
    bool yearInferred = false,
    bool ambiguous = false,
    CalendarDate? monthYear,
  }) {
    if (date == null || !_plausible(date)) return false;
    final alternative = monthYear != null && _plausible(monthYear) ? monthYear : null;
    _take(match.start, match.end);
    dates.add(
      _DateHit(
        start: match.start,
        end: match.end,
        date: date,
        precision: precision,
        yearInferred: yearInferred,
        ambiguous: ambiguous,
        monthYear: alternative,
      ),
    );
    return true;
  }

  /// The year that puts month/day nearest to today, for dates printed
  /// without one.
  CalendarDate? _withNearestYear(int month, int day) {
    CalendarDate? best;
    var bestDistance = 0;
    for (final year in [today.year - 1, today.year, today.year + 1]) {
      final candidate = CalendarDate.tryCreate(year, month, day);
      if (candidate == null) continue;
      final distance = today.daysUntil(candidate).abs();
      if (best == null || distance < bestDistance) {
        best = candidate;
        bestDistance = distance;
      }
    }
    return best;
  }

  /// Reads the first two numbers of an all-number date in the user's
  /// preferred order, falling back to the other order when only it is
  /// valid. Returns the date and whether both readings were possible.
  (CalendarDate?, bool) _dayMonthYear(int a, int b, int year) {
    final dayFirst = CalendarDate.tryCreate(year, b, a);
    final monthFirst = CalendarDate.tryCreate(year, a, b);
    if (dayFirst == null) return (monthFirst, false);
    if (monthFirst == null) return (dayFirst, false);
    if (a == b) return (dayFirst, false);
    return (order == DateOrder.monthFirst ? monthFirst : dayFirst, true);
  }

  void _findFullDates() {
    _scanPattern(_dayMonYear, (m) {
      final month = _monthWords[m.group(2)!];
      if (month == null) return false;
      return _addDate(
        m,
        CalendarDate.tryCreate(_year(m.group(3)!), month, int.parse(m.group(1)!)),
      );
    });
    _scanPattern(_monDayYear, (m) {
      final month = _monthWords[m.group(1)!];
      if (month == null) return false;
      return _addDate(
        m,
        CalendarDate.tryCreate(_year(m.group(3)!), month, int.parse(m.group(2)!)),
      );
    });
    _scanPattern(_monYear4, (m) {
      final month = _monthWords[m.group(1)!];
      if (month == null) return false;
      return _addDate(
        m,
        CalendarDate.tryCreate(int.parse(m.group(2)!), month, 1),
        precision: DatePrecision.month,
      );
    });
    for (final pattern in [_isoDate, _isoDateSpaced, _compactDate]) {
      _scanPattern(pattern, (m) {
        return _addDate(
          m,
          CalendarDate.tryCreate(
            int.parse(m.group(1)!),
            int.parse(m.group(2)!),
            int.parse(m.group(3)!),
          ),
        );
      });
    }
    _scanPattern(_numericYear4, (m) {
      final (date, ambiguous) = _dayMonthYear(
        int.parse(m.group(1)!),
        int.parse(m.group(3)!),
        int.parse(m.group(4)!),
      );
      return _addDate(m, date, ambiguous: ambiguous);
    });
    _scanPattern(_numericYear4Spaced, (m) {
      final (date, ambiguous) = _dayMonthYear(
        int.parse(m.group(1)!),
        int.parse(m.group(2)!),
        int.parse(m.group(3)!),
      );
      return _addDate(m, date, ambiguous: ambiguous);
    });
    _scanPattern(_numericYear2, (m) {
      final a = int.parse(m.group(1)!);
      final b = int.parse(m.group(3)!);
      final c = int.parse(m.group(4)!);
      // Japanese and Korean labels print yy.mm.dd; a first part above 31
      // can only be a year.
      final yearFirst = CalendarDate.tryCreate(2000 + a, b, c);
      final (dayMonth, ambiguous) = _dayMonthYear(a, b, 2000 + c);
      final yearFirstOk = yearFirst != null && _plausible(yearFirst);
      final dayMonthOk = dayMonth != null && _plausible(dayMonth);
      if (yearFirstOk &&
          (order == DateOrder.yearFirst || a > 31 || !dayMonthOk)) {
        return _addDate(m, yearFirst, ambiguous: dayMonthOk);
      }
      return _addDate(m, dayMonth, ambiguous: ambiguous || yearFirstOk);
    });
    _scanPattern(_yearMonth, (m) {
      return _addDate(
        m,
        CalendarDate.tryCreate(int.parse(m.group(1)!), int.parse(m.group(2)!), 1),
        precision: DatePrecision.month,
      );
    });
    _scanPattern(_monthYear, (m) {
      return _addDate(
        m,
        CalendarDate.tryCreate(int.parse(m.group(2)!), int.parse(m.group(1)!), 1),
        precision: DatePrecision.month,
      );
    });
    _scanPattern(_cjkMonthDay, (m) {
      final date = _withNearestYear(int.parse(m.group(1)!), int.parse(m.group(2)!));
      return _addDate(m, date, yearInferred: true);
    });
  }

  void _findPartialDates() {
    _scanPattern(_monNumber, (m) {
      final month = _monthWords[m.group(1)!];
      if (month == null) return false;
      final number = int.parse(m.group(2)!);
      final monthYear = m.group(2)!.length == 2
          ? CalendarDate.tryCreate(2000 + number, month, 1)
          : null;
      final day = _withNearestYear(month, number);
      if (day == null) {
        return _addDate(m, monthYear, precision: DatePrecision.month);
      }
      return _addDate(m, day, yearInferred: true, monthYear: monthYear);
    });
    _scanPattern(_dayMon, (m) {
      final month = _monthWords[m.group(2)!];
      if (month == null) return false;
      return _addDate(
        m,
        _withNearestYear(month, int.parse(m.group(1)!)),
        yearInferred: true,
      );
    });
    _scanPattern(_twoPart, (m) {
      final separator = m.group(2)!;
      if (_unitAfter.hasMatch(norm.substring(m.end))) return false;
      if (_currencyBefore(m.start)) return false;
      final a = int.parse(m.group(1)!);
      final b = int.parse(m.group(3)!);
      final twoDigitSecond = m.group(3)!.length == 2;
      if (separator == '.' && (order != DateOrder.dayFirst || !twoDigitSecond)) {
        // "28.12" is a European short date; elsewhere a dot means a price.
        return false;
      }
      final monthYear = separator != '.' && twoDigitSecond && a >= 1 && a <= 12
          ? CalendarDate.tryCreate(2000 + b, a, 1)
          : null;
      final dayFirst = a <= 31 && b <= 12 ? _withNearestYear(b, a) : null;
      final monthFirst = a <= 12 && b <= 31 ? _withNearestYear(a, b) : null;
      final preferred = order == DateOrder.dayFirst ? dayFirst : monthFirst;
      final other = order == DateOrder.dayFirst ? monthFirst : dayFirst;
      if (preferred != null) {
        return _addDate(
          m,
          preferred,
          yearInferred: true,
          ambiguous: other != null && a != b,
          monthYear: monthYear,
        );
      }
      if (monthYear != null) {
        return _addDate(m, monthYear, precision: DatePrecision.month);
      }
      return _addDate(m, other, yearInferred: true, monthYear: monthYear);
    });
  }

  bool _currencyBefore(int start) {
    var i = start - 1;
    while (i >= 0 && norm.codeUnitAt(i) == 0x20) {
      i--;
    }
    return i >= 0 && r'$€£¥₹'.contains(norm[i]);
  }

  static const Map<String, int> _numberWords = {
    'a': 1, 'an': 1, 'one': 1, 'two': 2, 'three': 3, 'four': 4, 'five': 5,
    'six': 6, 'seven': 7, 'eight': 8, 'nine': 9, 'ten': 10, 'eleven': 11,
    'twelve': 12,
  };

  static int? _cjkValue(String text) {
    final direct = int.tryParse(text);
    if (direct != null) return direct;
    const digits = {
      '一': 1, '二': 2, '两': 2, '三': 3, '四': 4, '五': 5, '六': 6, '七': 7,
      '八': 8, '九': 9,
    };
    final ten = text.indexOf('十');
    if (ten < 0) return text.length == 1 ? digits[text] : null;
    final tens = ten == 0 ? 1 : digits[text.substring(0, ten)];
    final rest = text.substring(ten + 1);
    final ones = rest.isEmpty ? 0 : digits[rest];
    if (tens == null || ones == null) return null;
    return tens * 10 + ones;
  }

  /// Builds a duration from an amount and a unit word in any supported
  /// language. Hours become whole days, rounded down.
  static ShelfDuration? _duration(int amount, String unit) {
    if (amount <= 0) return null;
    final DurationUnit kind;
    var value = amount;
    if (const {'d', 'day', 'days', '天', '日', '일'}.contains(unit)) {
      kind = DurationUnit.day;
    } else if (const {'w', 'week', 'weeks', 'wk', 'wks', '周', '週', '星期', '週間', '주'}
        .contains(unit)) {
      kind = DurationUnit.week;
    } else if (const {
      'm', 'month', 'months', 'mo', 'mos', 'mth', 'mths', '个月', '個月', 'か月',
      'ヶ月', 'カ月', 'ヵ月', '개월', '月',
    }.contains(unit)) {
      kind = DurationUnit.month;
    } else if (const {'y', 'year', 'years', 'yr', 'yrs', '年', '년'}.contains(unit)) {
      kind = DurationUnit.year;
    } else if (const {'h', 'hour', 'hours', 'hr', 'hrs', '小时', '小時', '个小时'}
        .contains(unit)) {
      kind = DurationUnit.day;
      value = amount ~/ 24;
    } else {
      return null;
    }
    final limit = switch (kind) {
      DurationUnit.day => 1500,
      DurationUnit.week => 200,
      DurationUnit.month => 120,
      DurationUnit.year => 10,
    };
    if (value > limit) return null;
    return ShelfDuration(value, kind);
  }

  bool _addDuration(RegExpMatch match, int? first, int? second, String unit) {
    if (first == null) return false;
    final amount = second != null && second < first ? second : first;
    final duration = _duration(amount, unit);
    if (duration == null) return false;
    _take(match.start, match.end);
    durations.add(_DurationHit(match.start, match.end, duration));
    return true;
  }

  void _findDurations() {
    _scanPattern(_durationWords, (m) {
      final second = m.group(2);
      return _addDuration(
        m,
        int.parse(m.group(1)!),
        second == null ? null : int.parse(second),
        m.group(3)!,
      );
    });
    _scanPattern(_durationSpelled, (m) {
      return _addDuration(m, _numberWords[m.group(1)!], null, m.group(2)!);
    });
    _scanPattern(_durationShort, (m) {
      return _addDuration(m, int.parse(m.group(1)!), null, m.group(2)!);
    });
    _scanPattern(_durationCjk, (m) {
      final second = m.group(2);
      return _addDuration(
        m,
        _cjkValue(m.group(1)!),
        second == null ? null : _cjkValue(second),
        m.group(3)!,
      );
    });
  }

  // ------------------------------------------------------------- association

  bool _hasTokenBetween(int start, int end, {bool durationsToo = true}) {
    for (final date in dates) {
      if (date.start >= start && date.start < end) return true;
    }
    if (durationsToo) {
      for (final duration in durations) {
        if (duration.start >= start && duration.start < end) return true;
      }
    }
    return false;
  }

  /// The wording that names [date]: the nearest date keyword before it,
  /// close enough and with nothing else in between.
  _KeywordHit? _labelFor(_DateHit date, Set<_KeywordHit> bound) {
    _KeywordHit? closest;
    for (final keyword in keywords) {
      if (keyword.start >= date.start) break;
      if (keyword.def.dates) closest = keyword;
    }
    if (closest == null || bound.contains(closest)) return null;
    final gap = norm.substring(closest.end, date.start);
    if (gap.length > 40) return null;
    if (_hasTokenBetween(closest.end, date.start)) return null;
    final kind = closest.def.kind;
    if ((kind == _Kw.opened || kind == _Kw.purchased) && !_tightGap.hasMatch(gap)) {
      return null;
    }
    return closest;
  }

  /// What a duration counts from, judged by the wording around it.
  _Context? _contextFor(_DurationHit duration) {
    // "3 days of opening": wording straight after the duration.
    for (final keyword in keywords) {
      if (keyword.start < duration.end) continue;
      if (keyword.start - duration.end > 4) break;
      if (keyword.def.suffix &&
          norm.substring(duration.end, keyword.start).trim().isEmpty) {
        return _contextOf(keyword.def.kind);
      }
      break;
    }
    // "Once opened, keep cool and use within 3 days": the nearest wording
    // before it on the same line, or shortly before on earlier lines.
    _KeywordHit? nearest;
    for (final keyword in keywords) {
      if (keyword.end > duration.start) break;
      if (!keyword.def.prefix) continue;
      if (_hasTokenBetween(keyword.end, duration.start, durationsToo: false)) {
        continue;
      }
      nearest = keyword;
    }
    if (nearest == null) return null;
    final lineStart = duration.start == 0
        ? 0
        : norm.lastIndexOf('\n', duration.start - 1) + 1;
    if (nearest.start >= lineStart || duration.start - nearest.end <= 80) {
      return _contextOf(nearest.def.kind);
    }
    return null;
  }

  static _Context? _contextOf(_Kw kind) => switch (kind) {
    _Kw.opened => _Context.opening,
    _Kw.purchased => _Context.purchase,
    _Kw.produced ||
    _Kw.shelfLife ||
    _Kw.useBy ||
    _Kw.bestBefore ||
    _Kw.bestBeforeEnd ||
    _Kw.expires ||
    _Kw.freezeBy => _Context.shelfLife,
    _Kw.sellBy || _Kw.displayUntil || _Kw.ignore => null,
  };

  static DateKind? _dateKindOf(_Kw kind) => switch (kind) {
    _Kw.useBy => DateKind.useBy,
    _Kw.bestBefore || _Kw.bestBeforeEnd || _Kw.shelfLife => DateKind.bestBefore,
    _Kw.expires => DateKind.expires,
    _Kw.sellBy => DateKind.sellBy,
    _Kw.displayUntil => DateKind.displayUntil,
    _Kw.freezeBy => DateKind.freezeBy,
    _Kw.produced || _Kw.opened || _Kw.purchased || _Kw.ignore => null,
  };

  String _snippet(int start, int end) {
    final text = original.substring(start, end).replaceAll(RegExp(r'\s+'), ' ').trim();
    return text.length > 60 ? '${text.substring(0, 57)}...' : text;
  }

  String _raw(_DateHit hit) => _snippet(hit.start, hit.end);

  PrintedDateRule _printed(DateKind kind, _DateHit hit, int snippetStart, {bool preferMonthYear = false}) {
    var date = hit.date;
    var precision = hit.precision;
    final alternative = hit.monthYear;
    if (preferMonthYear && alternative != null) {
      date = alternative;
      precision = DatePrecision.month;
    } else {
      if (hit.ambiguous) {
        notes.add(
          ParseNote(ParseNoteKind.ambiguousDate, quote: _raw(hit), date: date),
        );
      }
      if (hit.yearInferred && precision == DatePrecision.day) {
        notes.add(
          ParseNote(ParseNoteKind.yearAssumed, quote: _raw(hit), date: date),
        );
      }
    }
    return PrintedDateRule(
      kind: kind,
      date: precision == DatePrecision.month ? date.startOfMonth : date,
      precision: precision,
      source: RuleSource.label,
      snippet: _snippet(snippetStart, hit.end),
    );
  }

  LabelParseResult _assemble() {
    final printed = <PrintedDateRule>[];
    final productionDates = <_DateHit>[];
    final unlabeled = <_DateHit>[];
    final bound = <_KeywordHit>{};
    CalendarDate? openedOn;
    CalendarDate? purchasedOn;

    for (final hit in dates) {
      final keyword = _labelFor(hit, bound);
      if (keyword == null) {
        unlabeled.add(hit);
        continue;
      }
      bound.add(keyword);
      switch (keyword.def.kind) {
        case _Kw.produced:
          productionDates.add(hit);
        case _Kw.opened:
          openedOn ??= hit.date;
        case _Kw.purchased:
          purchasedOn ??= hit.date;
        default:
          final kind = _dateKindOf(keyword.def.kind);
          if (kind == null) {
            unlabeled.add(hit);
          } else {
            printed.add(
              _printed(
                kind,
                hit,
                keyword.start,
                preferMonthYear:
                    keyword.def.kind == _Kw.expires ||
                    keyword.def.kind == _Kw.bestBeforeEnd,
              ),
            );
          }
      }
    }

    // OCR often reads a heading such as "BEST BEFORE: SEE TOP" apart from
    // the date stamped elsewhere. Pair a lone unmatched heading with the
    // latest stray date.
    final looseHeadings = [
      for (final keyword in keywords)
        if (keyword.def.dates &&
            !bound.contains(keyword) &&
            _dateKindOf(keyword.def.kind) != null &&
            keyword.def.kind != _Kw.shelfLife)
          keyword,
    ];
    if (printed.isEmpty && looseHeadings.length == 1 && unlabeled.isNotEmpty) {
      final heading = looseHeadings.single;
      final latest = unlabeled.reduce((a, b) => b.date > a.date ? b : a);
      unlabeled.remove(latest);
      printed.add(
        _printed(
          _dateKindOf(heading.def.kind)!,
          latest,
          latest.start,
          preferMonthYear:
              heading.def.kind == _Kw.expires ||
              heading.def.kind == _Kw.bestBeforeEnd,
        ),
      );
      notes.add(
        ParseNote(
          ParseNoteKind.headingMatched,
          quote: _raw(latest),
          heading: _snippet(heading.start, heading.end),
        ),
      );
    }

    final shelfLives = <_DurationHit>[];
    final afterOpening = <_DurationHit>[];
    final afterPurchase = <_DurationHit>[];
    var assumedOpening = false;
    for (final duration in durations) {
      switch (_contextFor(duration)) {
        case _Context.opening:
          afterOpening.add(duration);
        case _Context.purchase:
          afterPurchase.add(duration);
        case _Context.shelfLife:
          shelfLives.add(duration);
        case null:
          afterOpening.add(duration);
          assumedOpening = true;
      }
    }

    _DurationHit shortest(List<_DurationHit> hits) => hits.reduce(
      (a, b) => b.duration.approximateDays < a.duration.approximateDays ? b : a,
    );

    final rules = <LabelRule>[...printed];

    if (shelfLives.isNotEmpty) {
      final life = shortest(shelfLives);
      CalendarDate? producedOn;
      if (productionDates.isNotEmpty) {
        producedOn = productionDates.first.date;
      } else if (unlabeled.isNotEmpty) {
        // Labels with a production date and a shelf life often stamp the
        // date away from its heading. Prefer a stray date already past.
        final past = unlabeled.where((hit) => hit.date <= today).toList();
        final pool = past.isNotEmpty ? past : unlabeled;
        final pick = pool.reduce((a, b) => b.date < a.date ? b : a);
        unlabeled.remove(pick);
        producedOn = pick.date;
        notes.add(
          ParseNote(
            ParseNoteKind.productionDateTaken,
            quote: _raw(pick),
            date: pick.date,
          ),
        );
      }
      // Without a production date the shelf life only helps when nothing
      // else on the label gives a date.
      if (producedOn != null || printed.isEmpty) {
        rules.add(
          ShelfLifeRule(
            producedOn: producedOn,
            duration: life.duration,
            source: RuleSource.label,
            snippet: _snippet(life.start, life.end),
          ),
        );
      }
      if (producedOn == null && printed.isEmpty) {
        notes.add(
          ParseNote(
            ParseNoteKind.shelfLifeWithoutProductionDate,
            quote: _snippet(life.start, life.end),
            duration: life.duration,
          ),
        );
      }
    } else if (productionDates.isNotEmpty && printed.isEmpty) {
      final produced = productionDates.first;
      rules.add(
        ShelfLifeRule(
          producedOn: produced.date,
          source: RuleSource.label,
          snippet: _raw(produced),
        ),
      );
      notes.add(
        ParseNote(
          ParseNoteKind.productionDateWithoutShelfLife,
          quote: _raw(produced),
          date: produced.date,
        ),
      );
    }

    if (afterOpening.isNotEmpty) {
      final hit = shortest(afterOpening);
      rules.add(
        AfterOpeningRule(
          duration: hit.duration,
          source: RuleSource.label,
          snippet: _snippet(hit.start, hit.end),
        ),
      );
      if (assumedOpening) {
        notes.add(
          ParseNote(
            ParseNoteKind.assumedAfterOpening,
            quote: _snippet(hit.start, hit.end),
            duration: hit.duration,
          ),
        );
      }
    }

    if (afterPurchase.isNotEmpty) {
      final hit = shortest(afterPurchase);
      rules.add(
        AfterPurchaseRule(
          duration: hit.duration,
          source: RuleSource.label,
          snippet: _snippet(hit.start, hit.end),
        ),
      );
    }

    if (printed.isEmpty && shelfLives.isEmpty && unlabeled.isNotEmpty) {
      unlabeled.sort((a, b) => a.date.compareTo(b.date));
      final latest = unlabeled.last;
      rules.insert(
        0,
        PrintedDateRule(
          kind: DateKind.bestBefore,
          date: latest.date,
          precision: latest.precision,
          source: RuleSource.label,
          snippet: _raw(latest),
        ),
      );
      notes.add(
        ParseNote(
          ParseNoteKind.readAsBestBefore,
          quote: _raw(latest),
          date: latest.date,
        ),
      );
      if (unlabeled.length > 1) {
        notes.add(
          ParseNote(
            ParseNoteKind.ignoredProductionDate,
            quote: _raw(unlabeled.first),
            date: unlabeled.first.date,
          ),
        );
      }
    }

    final unique = <LabelRule>[];
    for (final rule in rules) {
      if (!unique.contains(rule)) unique.add(rule);
    }
    return LabelParseResult(
      rules: unique,
      notes: notes.toSet().toList(),
      openedOn: openedOn,
      purchasedOn: purchasedOn,
    );
  }
}
