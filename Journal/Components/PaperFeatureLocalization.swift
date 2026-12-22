import Foundation

enum PaperFeatureLocalization {
    private enum Language: Int {
        case english
        case dutch
        case french
        case german
        case spanish
        case italian
        case portuguese
        case simplifiedChinese
        case japanese
        case arabic
    }

    static func localized(_ source: String, locale: Locale) -> String {
        guard let values = catalog[source] else {
            return source
        }

        let index = language(for: locale).rawValue
        guard values.indices.contains(index) else {
            return source
        }

        return values[index]
    }

    private static func language(for locale: Locale) -> Language {
        let identifier = locale.identifier.lowercased()

        if identifier.hasPrefix("nl") {
            return .dutch
        }
        if identifier.hasPrefix("fr") {
            return .french
        }
        if identifier.hasPrefix("de") {
            return .german
        }
        if identifier.hasPrefix("es") {
            return .spanish
        }
        if identifier.hasPrefix("it") {
            return .italian
        }
        if identifier.hasPrefix("pt") {
            return .portuguese
        }
        if identifier.hasPrefix("zh") {
            return .simplifiedChinese
        }
        if identifier.hasPrefix("ja") {
            return .japanese
        }
        if identifier.hasPrefix("ar") {
            return .arabic
        }

        return .english
    }

    private static let catalog: [String: [String]] = [
        "Paper & Pencil": [
            "Paper & Pencil",
            "Papier en potlood",
            "Papier et crayon",
            "Papier und Stift",
            "Papel y lápiz",
            "Carta e matita",
            "Papel e lápis",
            "纸张与铅笔",
            "用紙と鉛筆",
            "الورق والقلم"
        ],
        "Note background": [
            "Note background",
            "Notitieachtergrond",
            "Arrière-plan de la note",
            "Notizhintergrund",
            "Fondo de la nota",
            "Sfondo della nota",
            "Fundo da nota",
            "笔记背景",
            "ノートの背景",
            "خلفية الملاحظة"
        ],
        "Ruled lines": [
            "Ruled lines",
            "Gelinieerd",
            "Lignes",
            "Liniert",
            "Líneas",
            "Righe",
            "Linhas",
            "横线纸",
            "罫線",
            "أسطر"
        ],
        "Square grid": [
            "Square grid",
            "Ruitjes",
            "Quadrillage",
            "Karoraster",
            "Cuadrícula",
            "Quadretti",
            "Quadrícula",
            "方格纸",
            "方眼",
            "شبكة مربعات"
        ],
        "Dotted paper": [
            "Dotted paper",
            "Stippenpapier",
            "Papier pointillé",
            "Punktraster",
            "Papel punteado",
            "Carta puntinata",
            "Papel pontilhado",
            "点阵纸",
            "ドット方眼",
            "ورق منقّط"
        ],
        "Plain paper": [
            "Plain paper",
            "Blanco papier",
            "Papier uni",
            "Blankopapier",
            "Papel liso",
            "Carta semplice",
            "Papel liso",
            "空白纸",
            "無地",
            "ورق فارغ"
        ],
        "Choose the paper used while typing and drawing. Typed text follows the ruled lines.": [
            "Choose the paper used while typing and drawing. Typed text follows the ruled lines.",
            "Kies het papier voor typen en tekenen. Getypte tekst volgt de lijnen.",
            "Choisissez le papier utilisé pour écrire et dessiner. Le texte saisi suit les lignes.",
            "Wähle das Papier zum Tippen und Zeichnen. Getippter Text folgt den Linien.",
            "Elige el papel para escribir y dibujar. El texto escrito sigue las líneas.",
            "Scegli la carta usata per scrivere e disegnare. Il testo digitato segue le righe.",
            "Escolha o papel utilizado para escrever e desenhar. O texto digitado acompanha as linhas.",
            "选择输入和绘图时使用的纸张。输入的文字会沿横线排列。",
            "入力や描画に使う用紙を選びます。入力した文字は罫線に沿って配置されます。",
            "اختر الورق المستخدم للكتابة والرسم. يتبع النص المكتوب الأسطر."
        ],
        "Show Pencil on timeline": [
            "Show Pencil on timeline",
            "Toon potlood op de tijdlijn",
            "Afficher le crayon dans la chronologie",
            "Stift in der Zeitleiste anzeigen",
            "Mostrar el lápiz en la cronología",
            "Mostra la matita nella cronologia",
            "Mostrar o lápis na cronologia",
            "在时间线上显示铅笔",
            "タイムラインに鉛筆を表示",
            "إظهار القلم في الخط الزمني"
        ],
        "When enabled, a Pencil button appears on the timeline so you can start a drawing note quickly.": [
            "When enabled, a Pencil button appears on the timeline so you can start a drawing note quickly.",
            "Wanneer dit is ingeschakeld, verschijnt er een potloodknop op de tijdlijn om snel een tekeningnotitie te beginnen.",
            "Lorsque cette option est activée, un bouton Crayon apparaît dans la chronologie pour commencer rapidement une note dessinée.",
            "Wenn diese Option aktiviert ist, erscheint in der Zeitleiste eine Stifttaste, mit der du schnell eine Zeichnungsnotiz beginnen kannst.",
            "Cuando está activado, aparece un botón de lápiz en la cronología para iniciar rápidamente una nota dibujada.",
            "Quando è attivo, nella cronologia compare un pulsante Matita per iniziare rapidamente una nota disegnata.",
            "Quando está ativo, aparece um botão de lápis na cronologia para iniciar rapidamente uma nota desenhada.",
            "启用后，时间线上会显示铅笔按钮，方便快速开始绘图笔记。",
            "有効にすると、タイムラインに鉛筆ボタンが表示され、すぐに描画ノートを始められます。",
            "عند التفعيل، يظهر زر القلم في الخط الزمني لتتمكن من بدء ملاحظة مرسومة بسرعة."
        ],
        "Pencil": [
            "Pencil",
            "Potlood",
            "Crayon",
            "Stift",
            "Lápiz",
            "Matita",
            "Lápis",
            "铅笔",
            "鉛筆",
            "القلم"
        ],
        "Start a Pencil note": [
            "Start a Pencil note",
            "Begin een potloodnotitie",
            "Commencer une note au crayon",
            "Stiftnotiz beginnen",
            "Iniciar una nota a lápiz",
            "Inizia una nota a matita",
            "Iniciar uma nota a lápis",
            "开始铅笔笔记",
            "鉛筆ノートを始める",
            "بدء ملاحظة بالقلم"
        ],
        "Draw with Apple Pencil or your finger. The drawing is saved as a photo in this entry.": [
            "Draw with Apple Pencil or your finger. The drawing is saved as a photo in this entry.",
            "Teken met Apple Pencil of je vinger. De tekening wordt als foto in deze notitie bewaard.",
            "Dessinez avec l’Apple Pencil ou votre doigt. Le dessin est enregistré comme photo dans cette entrée.",
            "Zeichne mit dem Apple Pencil oder deinem Finger. Die Zeichnung wird als Foto in diesem Eintrag gespeichert.",
            "Dibuja con el Apple Pencil o con el dedo. El dibujo se guarda como foto en esta entrada.",
            "Disegna con Apple Pencil o con il dito. Il disegno viene salvato come foto in questa voce.",
            "Desenhe com o Apple Pencil ou com o dedo. O desenho é guardado como fotografia nesta entrada.",
            "使用 Apple Pencil 或手指绘图。绘图会作为照片保存在此条目中。",
            "Apple Pencilまたは指で描けます。描画はこの記録に写真として保存されます。",
            "ارسم باستخدام Apple Pencil أو إصبعك. يُحفظ الرسم كصورة في هذا الإدخال."
        ],
        "Clear drawing": [
            "Clear drawing",
            "Tekening wissen",
            "Effacer le dessin",
            "Zeichnung löschen",
            "Borrar dibujo",
            "Cancella disegno",
            "Limpar desenho",
            "清除绘图",
            "描画を消去",
            "مسح الرسم"
        ],
        "Drawing not saved": [
            "Drawing not saved",
            "Tekening niet bewaard",
            "Dessin non enregistré",
            "Zeichnung nicht gespeichert",
            "Dibujo no guardado",
            "Disegno non salvato",
            "Desenho não guardado",
            "绘图未保存",
            "描画を保存できませんでした",
            "لم يتم حفظ الرسم"
        ],
        "Journal could not save the Pencil drawing.": [
            "Journal could not save the Pencil drawing.",
            "Dagboek kon de potloodtekening niet bewaren.",
            "Journal n’a pas pu enregistrer le dessin au crayon.",
            "Tagebuch konnte die Stiftzeichnung nicht speichern.",
            "Diario no pudo guardar el dibujo a lápiz.",
            "Diario non ha potuto salvare il disegno a matita.",
            "O Diário não conseguiu guardar o desenho a lápis.",
            "日记无法保存铅笔绘图。",
            "ジャーナルは鉛筆の描画を保存できませんでした。",
            "تعذّر على اليوميات حفظ الرسم بالقلم."
        ]
    ]
}