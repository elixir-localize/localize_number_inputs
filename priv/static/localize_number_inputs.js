// Localize.Inputs Phoenix LiveView hooks.
//
// Exports two hooks:
//
//   NumberInput — locale-aware live formatting for plain numbers,
//                 and for the figure of a percent input
//   UnitPicker  — the searchable unit-of-measure picker
//
// AutoNumeric (https://autonumeric.org/) is a *peer* dependency.
// Install it in the host app:
//
//   npm install autonumeric
//
// And expose it on window before importing these hooks, or call
// `configure({ AutoNumeric })` before constructing your
// LiveSocket. Without AutoNumeric the hook degrades to the Path A
// baseline: the input still works, the server-side parser still
// accepts whatever the user typed, but live formatting and cursor
// preservation are off.
//
// AutoNumeric writes and accepts Latin digits only, so it runs
// only in locales that write Latin digits. In a locale with
// digits of its own (fa, ar-EG, ckb, bn, mr, my…) the hook
// formats the field itself as the user types, in the locale's
// digits, separators and minus sign, with or without AutoNumeric
// loaded. It reads digits typed in the locale's script, in Latin,
// in Arabic-Indic and in Extended Arabic-Indic, and writes them
// in the locale's script, which the server's parser reads.

let AutoNumericCtor =
  (typeof window !== "undefined" && window.AutoNumeric) || null;

/** Inject a specific AutoNumeric constructor (for bundlers that
 *  don't put it on window). Call this before `new LiveSocket`. */
export function configure({ AutoNumeric }) {
  AutoNumericCtor = AutoNumeric || AutoNumericCtor;
}

const LATIN_DIGITS = "0123456789";

function readData(el) {
  const d = el.dataset;
  const num = (v) => (v == null || v === "" ? null : Number(v));
  return {
    locale: d.locale || "en",
    decimal: d.decimal || ".",
    group: d.group || ",",
    grouping: d.grouping || "3,3",
    minus: d.minus || "-",
    digits: d.digits && [...d.digits].length === 10 ? d.digits : LATIN_DIGITS,
    integer: d.integer === "true",
    decimals: num(d.decimals),
    percent: d.percent || null,
    formatterOptions: readFormatterOptions(d.formatterOptions),
  };
}

// AutoNumeric takes a minus sign of exactly one character. CLDR
// wraps the minus in direction marks in many locales (ar, he, fa,
// ckb, sd: "\u200e-", "\u061c-", "\u200e\u2212"), which AutoNumeric
// rejects by throwing. Drop the marks, and use "-" if anything
// other than one character is left.
const DIRECTION_MARKS = /[\u200e\u200f\u061c]/g;

function autoNumericMinus(minus) {
  const bare = (minus || "-").replace(DIRECTION_MARKS, "");
  return [...bare].length === 1 ? bare : "-";
}

// The server renders the locale's digit grouping as "first,rest":
// the size of the group next to the decimal separator, then of
// every group to its left. AutoNumeric supports four shapes: "3"
// (1,234,567), "2t" (12,34,567, the Indian lakh and crore), "2"
// (1,23,45,67) and "4" (123,4567). CLDR uses the first three;
// anything else falls back to "3".
const GROUP_SPACING = { "3,3": "3", "3,2": "2t", "2,2": "2", "4,4": "4" };

function autoNumericGroupSpacing(grouping) {
  return GROUP_SPACING[grouping] || "3";
}

// The fraction digits of the plain amount the server renders in
// `data-amount` ("1234.56789" has five).
function amountDecimals(amount) {
  const point = (amount || "").indexOf(".");
  return point === -1 ? 0 : amount.length - point - 1;
}

// AutoNumeric rounds what `set()` hands it to `decimalPlaces` and
// submits the rounded number, so the field allows at least the
// amount's own fraction digits: a stored value is shown as it is,
// for the server's validation to report, never rounded.
// `data-decimals` (else 6, or 0 for an integer field) governs the
// rest.
// The AutoNumeric options a caller may set with the component's
// `:formatter_options` attribute, which the server validates and
// renders as `data-formatter-options`. Everything else AutoNumeric
// is given (separators, grouping, minus sign, decimals, bounds)
// comes from the locale and the component's attributes, so that the
// server reads back the number the field writes. Any other key is
// ignored.
const FORMATTER_OPTIONS = new Set([
  "decimalCharacterAlternative",
  "allowDecimalPadding",
  "alwaysAllowDecimalCharacter",
  "caretPositionOnFocus",
  "selectOnFocus",
  "selectNumberOnly",
  "modifyValueOnWheel",
  "wheelStep",
  "modifyValueOnUpDownArrow",
  "upDownStep",
  "emptyInputBehavior",
  "leadingZero",
  "onInvalidPaste",
  "showOnlyNumbersOnFocus",
  "showWarnings",
]);

function readFormatterOptions(json) {
  if (!json) return {};
  let parsed;
  try {
    parsed = JSON.parse(json);
  } catch (_) {
    return {};
  }
  if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) return {};
  const options = {};
  for (const [name, value] of Object.entries(parsed)) {
    if (FORMATTER_OPTIONS.has(name)) options[name] = value;
  }
  return options;
}

// AutoNumeric's `update()` merges what it is given into its current
// settings, so a formatter option a patch takes away would keep its
// old value. Every allow-listed option therefore starts from
// AutoNumeric's own default, and the field's settings and the
// caller's options are laid over those.
function formatterDefaults() {
  const defaults =
    (AutoNumericCtor &&
      typeof AutoNumericCtor.getDefaultConfig === "function" &&
      AutoNumericCtor.getDefaultConfig()) ||
    {};
  const options = {};
  for (const name of FORMATTER_OPTIONS) {
    if (name in defaults) options[name] = defaults[name];
  }
  return options;
}

// The other of "." and "," types the decimal separator, unless it is the
// locale's group separator: in en and de it is, and a typed `1,000` or
// `1.000` would otherwise be read as 1.
function decimalAlternative(data) {
  const alternative = data.decimal === "." ? "," : ".";
  return alternative === data.group ? null : alternative;
}

function buildAutoNumericOptions(data, amount) {
  const configured = data.decimals ?? (data.integer ? 0 : 6);
  const decimals = Math.max(configured, amountDecimals(amount));

  const options = {
    ...formatterDefaults(),
    decimalCharacter: data.decimal,
    digitGroupSeparator: data.group,
    decimalCharacterAlternative: decimalAlternative(data),
    negativeSignCharacter: autoNumericMinus(data.minus),
    decimalPlaces: decimals,
    decimalPlacesShownOnFocus: decimals,
    decimalPlacesShownOnBlur: decimals,
    allowDecimalPadding: false,
    currencySymbol: "",
    selectOnFocus: false,
    modifyValueOnWheel: false,
    // The bounds are the server's to check, as in a locale with digits of
    // its own: AutoNumeric refused a keystroke whose value on the way was
    // out of range (typing 25 with `min` 18 left the field empty), cut 150
    // to 15 under `max` 100 and a number to 13 digits under its default
    // bound, and dropped a typed minus sign whenever the minimum was not
    // negative. It is given bounds it ignores, the minimum negative.
    minimumValue: "-10000000000000",
    maximumValue: "10000000000000",
    overrideMinMaxLimits: "ignore",
    onInvalidPaste: "clamp",
    digitalGroupSpacing: autoNumericGroupSpacing(data.grouping),
    ...data.formatterOptions,
  };

  // A caller's alternative may not be the group separator either.
  if (options.decimalCharacterAlternative === options.digitGroupSeparator) {
    options.decimalCharacterAlternative = null;
  }

  return options;
}

// ── Locale digits ───────────────────────────────────────────

// Digits a user may type whatever the locale: Latin, then
// Arabic-Indic (U+0660…) and Extended Arabic-Indic (U+06F0…),
// which Arabic and Persian keyboards produce. The locale's own
// digits are added to these when the field starts.
const TYPED_DIGITS = [LATIN_DIGITS, "\u0660\u0661\u0662\u0663\u0664\u0665\u0666\u0667\u0668\u0669",
  "\u06f0\u06f1\u06f2\u06f3\u06f4\u06f5\u06f6\u06f7\u06f8\u06f9"];

// The minus signs a user may type or paste: hyphen-minus, the
// minus sign, en and em dashes, and the small and full-width
// hyphen-minus that East Asian input methods write.
const MINUS_SIGNS = /[-\u2212\u2013\u2014\ufe63\uff0d]/;
const MINUS_SIGNS_ALL = /[-\u2212\u2013\u2014\ufe63\uff0d]/g;

// The most fraction digits a field is widened to for a paste, as many
// as `Parser.to_canonical/1` writes.
const MAX_PASTED_DECIMALS = 6144;

function usesOwnDigits(data) {
  return data.digits !== LATIN_DIGITS;
}

// Map every digit the user may type to its value.
function digitValues(data) {
  const values = new Map();
  for (const set of [...TYPED_DIGITS, data.digits]) {
    [...set].forEach((digit, value) => values.set(digit, value));
  }
  return values;
}

// The characters read as the decimal separator: the locale's,
// and "." and the Arabic decimal separator unless the locale
// groups with them.
function decimalSeparators(data) {
  return [data.decimal, ".", "\u066b"].filter((c) => c && c !== data.group);
}

function groupDigits(integer, grouping) {
  const [first, rest] = (grouping || "3,3").split(",").map(Number);
  if (!first || integer.length <= first) return [integer];
  const groups = [integer.slice(-first)];
  let remaining = integer.slice(0, -first);
  const size = rest || first;
  while (remaining.length > size) {
    groups.unshift(remaining.slice(-size));
    remaining = remaining.slice(0, -size);
  }
  if (remaining) groups.unshift(remaining);
  return groups;
}

// Reformat `value` in the locale's digits, separators and minus
// sign, and move `caret` so the same number of digits (and the
// decimal separator) stand before it. Characters that are no
// part of a number are dropped. Returns `{ value, caret }`.
//
// A minus sign anywhere makes the number negative, so a digit typed
// in front of the sign keeps it. A keystroke (`typed`) is held to the
// field's decimals, as AutoNumeric holds it, and a decimal separator
// typed in an integer field is ignored. Anything else, such as a
// paste, is never cut: `12.5` pasted into an integer field stays
// `12.5` for the server to report, where it read 125.
function formatOwnDigits(value, caret, data, typed = true) {
  const values = digitValues(data);
  const decimals = decimalSeparators(data);
  const maxFraction = data.integer ? 0 : (data.decimals ?? 6);
  const bare = value.replace(DIRECTION_MARKS, "").trim();
  const minus = autoNumericMinus(data.minus);
  const negative = MINUS_SIGNS.test(bare) || bare.includes(minus) || /^\(.*\)$/.test(bare);

  let integer = "";
  let fraction = "";
  let hasDecimal = false;
  let significant = 0;

  // `caret` counts UTF-16 code units, as `selectionStart` does.
  let offset = 0;

  [...value].forEach((char) => {
    const counts = offset < caret;
    offset += char.length;
    const isDigit = values.has(char);
    const isDecimal =
      !hasDecimal && (maxFraction > 0 || !typed) && decimals.includes(char);
    if (!isDigit && !isDecimal) return;

    if (isDecimal) {
      hasDecimal = true;
      if (counts) significant += 1;
    } else if (!hasDecimal) {
      integer += values.get(char);
      if (counts) significant += 1;
    } else if (!typed || fraction.length < maxFraction) {
      fraction += values.get(char);
      if (counts) significant += 1;
    }
  });

  // An integer field keeps a decimal separator only with digits after
  // it, which the server then reports.
  if (data.integer && hasDecimal && fraction === "") {
    hasDecimal = false;
    significant = Math.min(significant, integer.length);
  }

  // Leading zeros go, and the dropped digits stop counting
  // before the caret.
  const trimmed = integer.replace(/^0+(?=\d)/, "");
  significant = Math.max(0, significant - (integer.length - trimmed.length));
  if (hasDecimal && trimmed === "") {
    integer = "0";
    if (significant > 0) significant += 1;
  } else {
    integer = trimmed;
  }

  const ownDigits = [...data.digits];
  const native = (digits) => [...digits].map((d) => ownDigits[Number(d)]).join("");
  const prefix = negative ? data.minus : "";
  const parts = groupDigits(integer, data.grouping).map(native);
  let formatted = prefix + parts.join(data.group);
  if (hasDecimal) formatted += data.decimal + native(fraction);

  return { value: formatted, caret: caretAfter(formatted, prefix, significant, data) };
}

// The position in `formatted` just after the `count`th digit or
// decimal separator, counted after the minus sign.
function caretAfter(formatted, prefix, count, data) {
  const chars = [...formatted];
  let position = [...prefix].length;
  let seen = 0;
  while (seen < count && position < chars.length) {
    const char = chars[position];
    if (char !== data.group) seen += 1;
    position += 1;
  }
  return chars.slice(0, position).join("").length;
}

function startOwnDigits(hook) {
  if (hook.onOwnDigits) return;
  hook.onOwnDigits = (event) => {
    if (event.isComposing) return;
    const input = hook.input;
    const caret = input.selectionStart ?? input.value.length;
    // As with AutoNumeric, the field allows at least the server
    // amount's own fraction digits, so editing never truncates it.
    const configured = hook.data.decimals ?? (hook.data.integer ? 0 : 6);
    const decimals = Math.max(configured, amountDecimals(input.dataset.amount));
    const typed = event.inputType === "insertText";
    const result = formatOwnDigits(input.value, caret, { ...hook.data, decimals }, typed);
    if (result.value === input.value) return;
    input.value = result.value;
    if (document.activeElement === input) input.setSelectionRange(result.caret, result.caret);
  };
  hook.input.addEventListener("input", hook.onOwnDigits);

  // Deleting a group separator alone changes nothing, since the
  // field regroups at once. Step over it so Backspace and Delete
  // remove the digit beside it.
  hook.onOwnDigitsKey = (event) => {
    const input = hook.input;
    if (input.selectionStart !== input.selectionEnd) return;
    const caret = input.selectionStart;
    const group = hook.data.group;
    if (event.key === "Backspace" && input.value.slice(caret - group.length, caret) === group) {
      input.setSelectionRange(caret - group.length, caret - group.length);
    } else if (event.key === "Delete" && input.value.slice(caret, caret + group.length) === group) {
      input.setSelectionRange(caret + group.length, caret + group.length);
    }
  };
  hook.input.addEventListener("keydown", hook.onOwnDigitsKey);
}

function stopOwnDigits(hook) {
  if (!hook.onOwnDigits) return;
  hook.input.removeEventListener("input", hook.onOwnDigits);
  hook.input.removeEventListener("keydown", hook.onOwnDigitsKey);
  hook.onOwnDigits = null;
  hook.onOwnDigitsKey = null;
}

function cssEscape(value) {
  if (typeof window !== "undefined" && window.CSS && CSS.escape) return CSS.escape(value);
  return value.replace(/[^a-zA-Z0-9_-]/g, "\\$&");
}

// Clean a paste into a field without AutoNumeric: dashes and
// accounting parentheses become a minus sign, and the ends are
// trimmed. Space characters are left alone, since the server's
// parser reads any of them as the group separator in a locale
// that groups with a space. Cancelling the paste also cancels
// the browser's `input` event, so fire one for `phx-change`.
function paste_sanitize(event) {
  const text = (event.clipboardData || window.clipboardData).getData("text");
  if (!text) return;
  event.preventDefault();
  insertPaste(event.target, text);
}

// Write cleaned pasted text over the selection and fire `input`.
function insertPaste(input, text) {
  const cleaned = text
    .trim()
    .replace(/[\u2212\u2013\u2014]/g, "-")
    .replace(/^\(\s*(.*?)\s*\)$/, "-$1");
  const start = input.selectionStart || 0;
  const end = input.selectionEnd || 0;
  input.value = input.value.slice(0, start) + cleaned + input.value.slice(end);
  const cursor = start + cleaned.length;
  input.setSelectionRange(cursor, cursor);
  input.dispatchEvent(new Event("input", { bubbles: true }));
}

// ── Paste cleanup ───────────────────────────────────────────

// The percent signs read in every locale besides its own: ASCII,
// Arabic (U+066A), small (U+FE6A) and fullwidth (U+FF05).
const PERCENT_SIGNS = /[%\u066a\ufe6a\uff05]/g;

// Pasted text without its percent sign: the locale's own sign
// (`data-percent`, bidi marks and all) and the common ones. Text
// with no sign comes back as it is.
function withoutPercentSign(text, sign) {
  const own = (sign || "").replace(DIRECTION_MARKS, "");
  const bare = text.replace(DIRECTION_MARKS, "");
  const cleaned = (own ? bare.split(own).join("") : bare).replace(PERCENT_SIGNS, "");
  return cleaned === bare ? text : cleaned.trim();
}

// AutoNumeric drops a minus sign it does not use or that follows the
// number, and reads an amount in parentheses as positive, so
// "\u221245", "\uff0d45", "45-" and "(45)" would paste as 45, though
// the server reads each as -45. Text for AutoNumeric has every minus
// sign a user may paste, and the parentheses, written as the field's
// own minus, before the number. Rewriting text this function wrote
// changes nothing.
function forAutoNumeric(text, minus) {
  const signed = text
    .trim()
    .replace(MINUS_SIGNS_ALL, minus)
    .replace(/^\(\s*(.*?)\s*\)$/, minus + "$1");
  if (signed.startsWith(minus) || !signed.endsWith(minus)) return signed;
  return minus + signed.slice(0, -minus.length).trim();
}

// The fraction digits of pasted text: the digits after its one
// decimal separator.
function pastedDecimals(text, decimal) {
  const parts = text.split(decimal);
  if (parts.length !== 2) return 0;
  return (parts[1].match(/[0-9]/g) || []).length;
}

// AutoNumeric rounds a paste to the field's decimals: "12.5" pasted
// into an integer field became 13 and "1.239" with two decimals 1.24.
// The field is widened to the paste, so the number pasted is the
// number shown and submitted, and the server reports one that has
// too many decimals. A paste wider than the field can be widened
// to is left as text for the server. Returns whether AutoNumeric
// still formats the field.
function fitPastedDecimals(hook, text, settings) {
  const needed = pastedDecimals(text, settings.decimalCharacter);
  if (needed <= Number(settings.decimalPlaces)) return true;
  if (needed <= MAX_PASTED_DECIMALS) {
    const widened = {
      decimalPlaces: needed,
      decimalPlacesShownOnFocus: needed,
      decimalPlacesShownOnBlur: needed,
    };
    try {
      hook.an.update(widened);
      hook.options = { ...hook.options, ...widened };
      return true;
    } catch (error) {
      failAutoNumeric(hook, error);
      return false;
    }
  }
  const value = hook.input.value;
  stopAutoNumeric(hook);
  hook.input.value = value;
  usePlainInput(hook);
  return false;
}

// AutoNumeric drops the decimal alternative from pasted text, so `12.5`
// pasted into a fr field read as 125. A single alternative with no
// decimal separator is the decimal separator, as when it is typed; more
// than one, or one beside the decimal separator, groups digits in
// another convention and is dropped.
function withDecimalAlternative(text, decimal, alternative) {
  if (!alternative || alternative === decimal) return text;
  const parts = text.split(alternative);
  if (parts.length === 1) return text;
  if (parts.length === 2 && !text.includes(decimal)) return parts.join(decimal);
  return parts.join("");
}

// Paste cleanup that must run before the field's formatter reads
// the paste. A percent field holds the figure and shows the sign
// beside it, so pasting "45%" or "%45" puts 45 in it. A field
// AutoNumeric formats gets its minus signs as above. The capture
// listener runs before AutoNumeric's own and hands cleaned text on:
// to AutoNumeric as a new paste event, which it reads as it reads
// any paste (and which passes through here unchanged), and
// otherwise written into the field with an `input` event, which the
// locale-digits formatter and `phx-change` see. A plain field with
// nothing to take out is left to `paste_sanitize`.
function watchPaste(hook) {
  if (hook.onCleanPaste) return;
  hook.onCleanPaste = (event) => {
    const text = (event.clipboardData || window.clipboardData)?.getData("text");
    if (!text) return;
    const { figure, cleaned, settings } = pasteTexts(hook, text);

    if (hook.an) {
      if (!fitPastedDecimals(hook, cleaned, settings)) {
        event.preventDefault();
        event.stopImmediatePropagation();
        insertPaste(hook.input, figure);
        return;
      }
      if (cleaned === text || typeof DataTransfer !== "function") return;
      event.preventDefault();
      event.stopImmediatePropagation();
      const data = new DataTransfer();
      data.setData("text/plain", cleaned);
      hook.input.dispatchEvent(
        new ClipboardEvent("paste", { clipboardData: data, bubbles: true, cancelable: true }),
      );
    } else if (figure !== text) {
      event.preventDefault();
      event.stopImmediatePropagation();
      insertPaste(hook.input, figure);
    }
  };
  hook.onMissedPaste = (event) => pasteMissed(hook, event);
  hook.input.addEventListener("paste", hook.onCleanPaste, true);
  hook.input.addEventListener("beforeinput", hook.onMissedPaste, true);
}

function stopPaste(hook) {
  if (!hook.onCleanPaste) return;
  hook.input.removeEventListener("paste", hook.onCleanPaste, true);
  hook.input.removeEventListener("beforeinput", hook.onMissedPaste, true);
  hook.onCleanPaste = null;
  hook.onMissedPaste = null;
}

// The text of a paste as the field reads it: `figure` without a
// percent field's sign, and `cleaned` as AutoNumeric is given it,
// with every minus sign written as the field's AutoNumeric minus and
// the decimal alternative as the decimal separator.
function pasteTexts(hook, text) {
  const figure = hook.data.percent ? withoutPercentSign(text, hook.data.percent) : text;
  if (!hook.an) return { figure, cleaned: figure, settings: null };
  const settings = hook.an.getSettings();
  const cleaned = withDecimalAlternative(
    forAutoNumeric(figure, autoNumericMinus(hook.data.minus)),
    settings.decimalCharacter,
    settings.decimalCharacterAlternative,
  );
  return { figure, cleaned, settings };
}

// Some browser extensions (StopTheMadness, for one) stop every
// `paste` event before the page sees it. AutoNumeric then misses the
// paste, the browser inserts the text itself, and AutoNumeric puts
// its own number back when the user leaves the field. The browser's
// `beforeinput` for that insertion still arrives, and only when no
// listener cancelled the paste, which AutoNumeric always does with a
// paste it reads. Cancel the insertion and hand the text to the
// field as a paste; when that paste is stopped too, set the number
// the text gives. A field without AutoNumeric reads the inserted
// text as it is, and the server reads a percent sign in it.
function pasteMissed(hook, event) {
  if (!hook.an || event.inputType !== "insertFromPaste") return;
  const text = event.dataTransfer?.getData("text/plain") || event.data || "";
  if (!text) return;
  event.preventDefault();
  if (typeof DataTransfer === "function") {
    const data = new DataTransfer();
    data.setData("text/plain", text);
    const paste = new ClipboardEvent("paste", {
      clipboardData: data,
      bubbles: true,
      cancelable: true,
    });
    if (!hook.input.dispatchEvent(paste) || !hook.an) return;
  }
  const { figure, cleaned, settings } = pasteTexts(hook, text);
  if (!fitPastedDecimals(hook, cleaned, settings)) {
    insertPaste(hook.input, figure);
    return;
  }
  setPastedNumber(hook, cleaned);
}

// The number the field holds with the pasted text in place of the
// selection. Like AutoNumeric's own paste it keeps the digits, the
// decimal and group separators and the minus sign, and reads them in
// the field's settings. Text that leaves no number leaves the field
// as it was, as AutoNumeric leaves a paste it refuses. (`unformat`
// returns NaN for some text it cannot read, and passes other text,
// such as "4-5", through unchanged.)
function setPastedNumber(hook, text) {
  const input = hook.input;
  const settings = hook.an.getSettings();
  const start = input.selectionStart ?? input.value.length;
  const end = input.selectionEnd ?? start;
  const typed = input.value.slice(0, start) + text + input.value.slice(end);
  const kept = Array.from(typed)
    .filter(
      (character) =>
        (character >= "0" && character <= "9") ||
        character === settings.decimalCharacter ||
        character === settings.digitGroupSeparator ||
        character === settings.negativeSignCharacter,
    )
    .join("");
  if (!/[0-9]/.test(kept)) return;
  const number = AutoNumericCtor.unformat(kept, settings);
  if (typeof number !== "string" || !/^-?\d+(\.\d+)?$/.test(number)) return;
  try {
    hook.an.set(number);
  } catch (_error) {
    return;
  }
  input.dispatchEvent(new Event("input", { bubbles: true }));
}

// Start AutoNumeric from the plain amount the server renders in
// `data-amount` ("1234.56"), not from the formatted text.
// AutoNumeric reads a grouped integer such as "1.234" (de, nl,
// pt) as 1.234, and cannot read direction marks. Passing the
// amount to the constructor does not help either: it is parsed
// with the locale's separators, so "1234.56" becomes 123456 in
// de. Start AutoNumeric on an empty field and hand it the amount
// with `set()`, which reads a plain decimal.
function startAutoNumeric(hook) {
  const input = hook.input;
  const amount = input.dataset.amount;
  const serverValue = input.value;

  // Text without `data-amount` is text the server could not read
  // as a number. AutoNumeric would erase it, so leave it for the
  // user to correct, and start once the server sends an amount.
  if (amount === undefined && serverValue.trim() !== "") {
    usePlainInput(hook);
    return;
  }

  const valueAttribute = input.getAttribute("value");
  const options = buildAutoNumericOptions(hook.data, amount);
  stopPlainInput(hook);
  input.value = "";
  hook.anForm = input.form;
  markFormForStart(hook.anForm);

  try {
    hook.an = new AutoNumericCtor(input, options);
    rememberFormHandler(hook.anForm);
    if (amount !== undefined) hook.an.set(amount);
    hook.options = options;
  } catch (error) {
    // AutoNumeric throws on options it cannot use, such as a group
    // separator of more than one character. Keep the server's text
    // rather than leave the field blank.
    stopAutoNumeric(hook);
    input.value = serverValue;
    disableAutoNumeric(hook, error);
  }

  if (hook.an) watchFormReset(hook);

  // AutoNumeric copies the emptied value into the `value`
  // attribute when it starts, even if `set()` then throws. Put
  // the server's text back: a form reset restores from it, and
  // LiveView sends the reset value to the server.
  if (valueAttribute === null) {
    input.removeAttribute("value");
  } else {
    input.setAttribute("value", valueAttribute);
  }
}

// LiveView rewrites the value of an unfocused input on every
// patch without telling AutoNumeric, which keeps its own copy of
// the number and rewrites the field from it on mouseleave, focus
// and blur. A stale copy blanks the field, brings back an old
// value, or restores one the server cleared. Re-read the data
// attributes and the server's amount after each patch and hand
// them to AutoNumeric.
function syncAutoNumeric(hook) {
  if (!hook.input) return;

  hook.data = readData(hook.el);

  // A patch can change the locale, and with it whether the field
  // writes the locale's own digits or AutoNumeric's Latin ones.
  if (usesOwnDigits(hook.data)) {
    if (!hook.onOwnDigits) startField(hook);
    return;
  }
  if (hook.onOwnDigits) {
    startField(hook);
    return;
  }

  if (!AutoNumericCtor) return;

  // LiveView leaves a focused input's value alone, so the user's
  // typing stays authoritative until they leave the field.
  const focused = document.activeElement === hook.input;

  // A plain input: start AutoNumeric once the user has left the
  // field, unless it would be given the options and amount it last
  // rejected. A patch that brings other options or another amount
  // starts it again.
  if (!hook.an) {
    if (!focused && startKey(hook) !== hook.failedKey) startAutoNumeric(hook);
    return;
  }

  // The decimals are never narrowed below those of the number the
  // field holds, since AutoNumeric rounds it to them at once: a paste
  // of 12.5 into an integer field, which the server sends back with
  // no amount, became 13 before the field could step aside.
  const amount = hook.input.dataset.amount;
  const held = hook.an.getNumericString();
  const widest = amountDecimals(held) > amountDecimals(amount) ? held : amount;
  const options = buildAutoNumericOptions(hook.data, widest);
  if (JSON.stringify(options) !== JSON.stringify(hook.options)) {
    try {
      hook.an.update(options);
      hook.options = options;
    } catch (error) {
      failAutoNumeric(hook, error);
      return;
    }
  }

  if (focused) return;

  const value = hook.input.value;

  // Text the server could not read as a number: AutoNumeric
  // would erase it, so step aside until the server sends an
  // amount.
  if (amount === undefined && value.trim() !== "") {
    stopAutoNumeric(hook);
    hook.input.value = value;
    usePlainInput(hook);
    return;
  }

  const target = amount === undefined ? "" : amount;
  const inSync =
    hook.an.getNumericString() === target && value === hook.an.getFormatted();
  if (inSync) return;

  try {
    hook.an.set(target);
  } catch (error) {
    failAutoNumeric(hook, error);
  }
}

// A form reset puts the server's text back from the `value`
// attribute, and AutoNumeric then re-reads that text on a timer,
// which turns "1.234" (de, nl, pt) into 1.234. AutoNumeric adds
// its reset listener when it starts, before this one, so this
// timer runs after its own and hands it the plain amount.
function watchFormReset(hook) {
  const form = hook.input.form;
  if (!form) return;

  hook.form = form;
  hook.onReset = () => {
    setTimeout(() => {
      if (!hook.an) return;
      const amount = hook.input.dataset.amount;
      try {
        hook.an.set(amount === undefined ? "" : amount);
      } catch (error) {
        failAutoNumeric(hook, error);
      }
    }, 0);
  };
  form.addEventListener("reset", hook.onReset);
}

function stopAutoNumeric(hook) {
  if (hook.an) removeAutoNumeric(hook.an, hook.anForm);
  hook.an = null;

  if (hook.onReset) {
    hook.form.removeEventListener("reset", hook.onReset);
    hook.onReset = null;
  }
}

// ── AutoNumeric's form marks ─────────────────────────────────────
//
// AutoNumeric counts its fields on the parent <form> in
// `data-an-count` and names the form's submit and reset handlers in
// `data-an-form-handler`. The server renders neither, so a LiveView
// patch of the form removes both. AutoNumeric's `remove()` then
// throws ("The AutoNumeric object count on the form is incoherent")
// and leaves the field half torn down, and the next field to start
// attaches a second pair of form handlers. The hook therefore keeps
// one pair of handlers per form for the form's lifetime: it puts the
// marks back before each start, so AutoNumeric counts the field
// instead of attaching new handlers, and before each removal, with
// a count that keeps the handlers in place.
const formHandlerNames = new WeakMap();

function rememberFormHandler(form) {
  if (form && form.dataset.anFormHandler) {
    formHandlerNames.set(form, form.dataset.anFormHandler);
  }
}

function knownFormHandler(form) {
  const name = formHandlerNames.get(form);
  const handlers = window.aNFormHandlerMap;
  if (name === undefined || !handlers || !handlers.has(name)) return null;
  return name;
}

function markFormForStart(form) {
  if (!form) return;
  const name = knownFormHandler(form);
  if (name === null) {
    form.removeAttribute("data-an-count");
    form.removeAttribute("data-an-form-handler");
    return;
  }
  const count = Number(form.dataset.anCount) || 0;
  form.dataset.anFormHandler = name;
  form.dataset.anCount = String(Math.max(1, count));
}

function removeAutoNumeric(an, form) {
  const name = form ? knownFormHandler(form) : null;
  if (name !== null) {
    const count = Number(form.dataset.anCount) || 0;
    form.dataset.anFormHandler = name;
    form.dataset.anCount = String(Math.max(2, count));
  }
  try {
    an.remove();
  } catch (error) {
    console.warn("NumberInput: AutoNumeric did not detach cleanly.", error);
  }
}

// Remove AutoNumeric after it threw, keeping LiveView's value.
function failAutoNumeric(hook, error) {
  const value = hook.input.value;
  stopAutoNumeric(hook);
  hook.input.value = value;
  disableAutoNumeric(hook, error);
}

// What AutoNumeric would be started with: its options and the
// server's amount. A field AutoNumeric rejected is not started
// again until a patch changes one of them.
function startKey(hook) {
  const amount = hook.input.dataset.amount;
  return JSON.stringify([buildAutoNumericOptions(hook.data, amount), amount ?? null]);
}

function disableAutoNumeric(hook, error) {
  hook.an = null;
  hook.failedKey = startKey(hook);
  console.warn(
    "NumberInput: AutoNumeric rejected the options or value for locale " +
      `${hook.data.locale}; live formatting is off for this field.`,
    error,
  );
  usePlainInput(hook);
}

// Without AutoNumeric the form still submits and the server-side
// parser still accepts the locale-typed string. Only the live
// formatting and cursor preservation are lost.
function usePlainInput(hook) {
  if (hook.onPaste) return;
  hook.onPaste = paste_sanitize;
  hook.input.addEventListener("paste", hook.onPaste);
}

function stopPlainInput(hook) {
  if (!hook.onPaste) return;
  hook.input.removeEventListener("paste", hook.onPaste);
  hook.onPaste = null;
}

export const NumberInput = {
  mounted() {
    // `<.number_input>` puts the hook on a wrapper that holds the
    // input; `<.unit_input>` puts it, and the data attributes, on
    // the input itself.
    this.input = this.el.matches("input")
      ? this.el
      : this.el.querySelector("input.number-input-field");
    if (!this.input) return;

    this.data = readData(this.el);
    watchPaste(this);
    startField(this);
  },

  updated() {
    syncAutoNumeric(this);
  },

  destroyed() {
    stopAutoNumeric(this);
    stopOwnDigits(this);
    stopPaste(this);
  },
};

// No submit-time canonicalisation: the form value is the user's
// locale-formatted string, which the server parses with the
// locale. Wire format is identical with or without AutoNumeric
// loaded. A locale with digits of its own is formatted by the
// hook; any other by AutoNumeric when it is loaded.
function startField(hook) {
  stopAutoNumeric(hook);
  stopOwnDigits(hook);
  stopPlainInput(hook);
  hook.failedKey = null;

  if (usesOwnDigits(hook.data)) {
    startOwnDigits(hook);
  } else if (AutoNumericCtor) {
    startAutoNumeric(hook);
  } else {
    usePlainInput(hook);
  }
}

// Sheet-variant breakpoint (matches the CSS rule's expectation).
const UNIT_PICKER_SHEET_BREAKPOINT_PX = 600;

function unitCssEscape(value) {
  if (typeof window !== "undefined" && window.CSS && CSS.escape) return CSS.escape(value);
  return value.replace(/[^a-zA-Z0-9_-]/g, "\\$&");
}

export const UnitPicker = {
  mounted() {
    this.trigger = this.el.querySelector("[data-unit-picker-trigger]");
    this.overlay = this.el.querySelector("[data-unit-picker-overlay]");
    this.search = this.el.querySelector("[data-unit-picker-search]");
    this.list = this.el.querySelector("[data-unit-picker-list]");
    this.closeBtn = this.el.querySelector("[data-unit-picker-close]");
    this.valueInput = this.el.querySelector("[data-unit-picker-value]");
    this.empty = this.el.querySelector("[data-unit-picker-empty]");

    this.variant = this.el.dataset.variant || "auto";

    // A click on the trigger toggles the picker. Opening it again while
    // open added a second set of resize and scroll listeners and lost
    // the first.
    this.onTriggerClick = (e) => {
      e.preventDefault();
      if (this.isOpen()) {
        this.close();
      } else {
        this.open();
      }
    };
    this.onCloseClick = () => this.close();
    this.onSearchInput = () => this.filter();
    this.onListClick = (e) => {
      const row = e.target.closest("[data-unit-picker-row]");
      if (!row) return;
      // Mirror the CurrencyPicker contract: stop the document-level
      // outside-click handler from firing close()+refocus right after
      // we hand focus to the paired amount input.
      e.stopPropagation();
      e.preventDefault();
      this.selectCode(row.dataset.code, row.dataset.name);
    };
    this.onKeydown = (e) => this.handleKeydown(e);
    // A click or a Tab outside the picker closes it and leaves focus
    // where the user put it: refocusing the trigger took focus from
    // the field just clicked.
    this.onDocClick = (e) => {
      if (!this.el.contains(e.target)) this.close({ refocus: false });
    };
    this.onFocusOut = (e) => {
      const next = e.relatedTarget;
      if (this.isOpen() && next && !this.el.contains(next)) this.close({ refocus: false });
    };

    this.trigger.addEventListener("click", this.onTriggerClick);
    this.closeBtn.addEventListener("click", this.onCloseClick);
    this.search.addEventListener("input", this.onSearchInput);
    this.list.addEventListener("click", this.onListClick);
    this.el.addEventListener("keydown", this.onKeydown);
    this.el.addEventListener("focusout", this.onFocusOut);

    this.applySheetVariant();
  },

  destroyed() {
    this.trigger.removeEventListener("click", this.onTriggerClick);
    this.closeBtn.removeEventListener("click", this.onCloseClick);
    this.search.removeEventListener("input", this.onSearchInput);
    this.list.removeEventListener("click", this.onListClick);
    this.el.removeEventListener("keydown", this.onKeydown);
    this.el.removeEventListener("focusout", this.onFocusOut);
    document.removeEventListener("click", this.onDocClick);
    clearTimeout(this.openTimer);
    this.stopRepositioning();
  },

  isOpen() {
    return !this.overlay.hidden;
  },

  stopRepositioning() {
    if (!this.repositionHandler) return;
    window.removeEventListener("resize", this.repositionHandler);
    window.removeEventListener("scroll", this.repositionHandler, true);
    this.repositionHandler = null;
  },

  applySheetVariant() {
    const useSheet =
      this.variant === "sheet" ||
      (this.variant === "auto" &&
        window.matchMedia(`(max-width: ${UNIT_PICKER_SHEET_BREAKPOINT_PX}px)`).matches);
    this.el.classList.toggle("is-sheet", useSheet);
  },

  open() {
    if (this.isOpen()) return;
    this.overlay.hidden = false;
    this.trigger.setAttribute("aria-expanded", "true");
    this.applySheetVariant();

    // The picker is rendered inside .unit-input-wrapper, which has
    // overflow:hidden for its rounded corners. Float the overlay
    // with position:fixed so it escapes the clip region. The sheet
    // variant already uses position:fixed via CSS.
    if (!this.el.classList.contains("is-sheet")) {
      this.positionOverlay();
      this.repositionHandler = () => this.positionOverlay();
      window.addEventListener("resize", this.repositionHandler);
      window.addEventListener("scroll", this.repositionHandler, true);
    }

    // The document listener is added after the click that opened the
    // picker has finished bubbling. A picker closed or destroyed in
    // the meantime adds nothing.
    clearTimeout(this.openTimer);
    this.openTimer = setTimeout(() => {
      this.openTimer = null;
      if (!this.isOpen()) return;
      this.search.value = "";
      this.filter();
      this.search.focus();
      document.addEventListener("click", this.onDocClick);
    }, 0);
  },

  close({ refocus = true } = {}) {
    this.overlay.hidden = true;
    this.trigger.setAttribute("aria-expanded", "false");
    document.removeEventListener("click", this.onDocClick);
    clearTimeout(this.openTimer);
    this.openTimer = null;
    this.stopRepositioning();
    this.overlay.style.position = "";
    this.overlay.style.top = "";
    this.overlay.style.left = "";
    this.overlay.style.width = "";
    if (refocus) this.trigger.focus();
  },

  positionOverlay() {
    const rect = this.trigger.getBoundingClientRect();
    const overlayWidth = Math.max(rect.width, 320);
    const maxLeft = Math.max(8, window.innerWidth - overlayWidth - 8);
    this.overlay.style.position = "fixed";
    this.overlay.style.top = `${rect.bottom + 4}px`;
    // Right-align under the trigger when possible — better fit for
    // narrow viewports where the trigger sits on the right of an
    // input-and-picker pair.
    const preferred = rect.right - overlayWidth;
    this.overlay.style.left = `${Math.max(8, Math.min(preferred, maxLeft))}px`;
    this.overlay.style.width = `${overlayWidth}px`;
  },

  filter() {
    const term = this.search.value.trim().toLowerCase();
    const rows = this.list.querySelectorAll("[data-unit-picker-row]");
    let visible = 0;
    rows.forEach((row) => {
      const hay = `${row.dataset.code} ${row.dataset.name}`.toLowerCase();
      const match = !term || hay.includes(term);
      row.hidden = !match;
      if (match) visible++;
    });
    if (this.empty) this.empty.hidden = visible > 0;
  },

  selectCode(code, displayName) {
    if (!code) return;
    this.el.dataset.current = code;
    const labelNode = this.trigger.querySelector(".unit-picker-current");
    if (labelNode && displayName) labelNode.textContent = displayName;
    if (this.valueInput) {
      this.valueInput.value = code;
      this.valueInput.dispatchEvent(new Event("change", { bubbles: true }));
    }

    // Notify the enclosing unit-input wrapper (if any) so other
    // listeners can react to the unit changing (e.g. swap input
    // precision based on unit). The hidden input's change event
    // is also fired above for plain form-binding listeners.
    const wrapper = this.el.closest("[data-unit-input]");
    if (wrapper) {
      wrapper.dispatchEvent(
        new CustomEvent("localize-inputs:unit-change", {
          detail: { unit: code, displayName },
          bubbles: true,
        }),
      );
    }

    // Hand focus back to the paired amount input — picking a unit
    // is almost always followed by typing/adjusting the amount.
    const pairedInput = wrapper && wrapper.querySelector("input.unit-input-field");
    if (pairedInput) {
      this.close({ refocus: false });
      pairedInput.focus();
      const length = pairedInput.value.length;
      try {
        pairedInput.setSelectionRange(length, length);
      } catch (_) {
        // Not all input types support setSelectionRange; ignore.
      }
    } else {
      this.close();
    }
  },

  // Keys are the picker's only while it is open: a closed picker
  // leaves Escape to an enclosing dialog, and Enter to the form.
  handleKeydown(e) {
    if (!this.isOpen()) return;
    if (e.key === "Escape") {
      e.preventDefault();
      e.stopPropagation();
      this.close();
      return;
    }
    if (e.key === "ArrowDown" || e.key === "ArrowUp") {
      e.preventDefault();
      const rows = Array.from(
        this.list.querySelectorAll("[data-unit-picker-row]"),
      ).filter((row) => !row.hidden);
      if (rows.length === 0) return;
      const focused = document.activeElement;
      let idx = rows.indexOf(focused);
      idx = (idx + (e.key === "ArrowDown" ? 1 : -1) + rows.length) % rows.length;
      rows[idx].focus();
    } else if (e.key === "Enter") {
      // Enter chooses the focused row or, in the search box, the first
      // row the search leaves, and never submits the form the picker
      // is in. On the trigger and the close button it clicks them.
      const focused = document.activeElement;
      let row = null;
      if (focused && focused.matches && focused.matches("[data-unit-picker-row]")) {
        row = focused;
      } else if (focused === this.search) {
        row = Array.from(this.list.querySelectorAll("[data-unit-picker-row]")).find(
          (candidate) => !candidate.hidden,
        );
      } else {
        return;
      }
      e.preventDefault();
      if (row) this.selectCode(row.dataset.code, row.dataset.name);
    }
  },
};

// ── DatePicker hook ─────────────────────────────────────────
//
// Renders a Gregorian month grid in an overlay anchored to a
// trigger button. Day clicks set both the visible text input
// (formatted via Intl.DateTimeFormat) and a hidden ISO input
// (the wire format).
//
// Data attributes read from the wrapper:
//   data-locale          BCP-47 locale (e.g. "en-GB")
//   data-display-format  Intl.DateTimeFormat option key,
//                        one of: short | medium | long | full
//                        (default: medium)
//   data-first-day       1..7 with 1=Monday, 7=Sunday
//                        (default derived from locale).
//   data-min             ISO date — earliest selectable day
//   data-max             ISO date — latest selectable day
//   data-variant         "auto" | "dropdown" | "sheet"
//
// Wire format on the hidden input is always ISO YYYY-MM-DD.

const DATE_PICKER_SHEET_BREAKPOINT_PX = 600;


function escapeHtml(str) {
  return String(str)
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&#39;");
}

export default { NumberInput, UnitPicker, configure };
