import Foundation
import ObjectiveC
import Observation
import SwiftUI

enum AppLanguage: String, CaseIterable, Identifiable, Sendable {
    case english = "en"
    case dutch = "nl"
    case french = "fr"
    case german = "de"
    case spanish = "es"
    case italian = "it"
    case portuguese = "pt-PT"
    case simplifiedChinese = "zh-Hans"
    case japanese = "ja"
    case arabic = "ar"

    var id: String { rawValue }

    var nativeName: String {
        switch self {
        case .english:
            return "English"
        case .dutch:
            return "Nederlands"
        case .french:
            return "Français"
        case .german:
            return "Deutsch"
        case .spanish:
            return "Español"
        case .italian:
            return "Italiano"
        case .portuguese:
            return "Português"
        case .simplifiedChinese:
            return "简体中文"
        case .japanese:
            return "日本語"
        case .arabic:
            return "العربية"
        }
    }

    var locale: Locale {
        Locale(identifier: rawValue)
    }

    var layoutDirection: LayoutDirection {
        self == .arabic ? .rightToLeft : .leftToRight
    }

    fileprivate var catalogIndex: Int {
        switch self {
        case .english: return 0
        case .dutch: return 1
        case .french: return 2
        case .german: return 3
        case .spanish: return 4
        case .italian: return 5
        case .portuguese: return 6
        case .simplifiedChinese: return 7
        case .japanese: return 8
        case .arabic: return 9
        }
    }
}

@MainActor
@Observable
final class LanguageManager {
    private static let cloudKey = "journal.selectedLanguage.v1"

    @ObservationIgnored
    @AppStorage("selectedLanguage") private var storedLanguageCode = AppLanguage.english.rawValue

    private(set) var selectedLanguage: AppLanguage = .english

    init() {
        JournalLocalization.install()

        let cloudCode = CloudSyncService.shared.keyValue(forKey: Self.cloudKey)
        let language = cloudCode
            .flatMap(AppLanguage.init(rawValue:))
            ?? AppLanguage(rawValue: storedLanguageCode)
            ?? .english

        selectedLanguage = language
        storedLanguageCode = language.rawValue
        JournalLocalization.setLanguage(language)
    }

    var locale: Locale {
        selectedLanguage.locale
    }

    var layoutDirection: LayoutDirection {
        selectedLanguage.layoutDirection
    }

    func select(_ language: AppLanguage) {
        guard language != selectedLanguage else { return }

        selectedLanguage = language
        storedLanguageCode = language.rawValue
        JournalLocalization.setLanguage(language)
        CloudSyncService.shared.saveKeyValue(
            language.rawValue,
            forKey: Self.cloudKey
        )
    }

    func refreshFromCloud() {
        guard let code = CloudSyncService.shared.keyValue(forKey: Self.cloudKey),
              let language = AppLanguage(rawValue: code),
              language != selectedLanguage else {
            return
        }

        selectedLanguage = language
        storedLanguageCode = language.rawValue
        JournalLocalization.setLanguage(language)
    }
}

enum JournalLocalization {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var activeLanguage: AppLanguage = .english
    nonisolated(unsafe) private static var didInstall = false

    private static let catalog: [String: [String]] = {
        var result: [String: [String]] = [:]

        for line in catalogRows.split(separator: "\n", omittingEmptySubsequences: true) {
            let columns = line.components(separatedBy: "§")
            guard columns.count == 11 else { continue }
            result[columns[0]] = Array(columns.dropFirst())
        }

        return result
    }()

    static func install() {
        lock.lock()
        let shouldInstall = !didInstall
        didInstall = true
        lock.unlock()

        guard shouldInstall,
              let original = class_getInstanceMethod(
                Bundle.self,
                #selector(Bundle.localizedString(forKey:value:table:))
              ),
              let replacement = class_getInstanceMethod(
                Bundle.self,
                #selector(Bundle.journalLocalizedString(forKey:value:table:))
              ) else {
            return
        }

        method_exchangeImplementations(original, replacement)
    }

    static func setLanguage(_ language: AppLanguage) {
        lock.lock()
        activeLanguage = language
        lock.unlock()
    }

    static func localized(_ source: String) -> String {
        let language = currentLanguage()

        if let values = catalog[source],
           values.indices.contains(language.catalogIndex) {
            return values[language.catalogIndex]
        }

        if let dynamic = localizedDynamic(source, language: language) {
            return dynamic
        }

        return source
    }

    static func format(_ key: String, _ arguments: String...) -> String {
        formatted(localized(key), arguments: arguments)
    }

    private static func currentLanguage() -> AppLanguage {
        lock.lock()
        let language = activeLanguage
        lock.unlock()
        return language
    }

    private static func localizedDynamic(
        _ source: String,
        language: AppLanguage
    ) -> String? {
        if source.hasPrefix("Version "),
           let opening = source.lastIndex(of: "("),
           source.hasSuffix(")") {
            let versionStart = source.index(
                source.startIndex,
                offsetBy: "Version ".count
            )
            let version = String(source[versionStart..<source.index(before: opening)])
                .trimmingCharacters(in: .whitespaces)
            let buildStart = source.index(after: opening)
            let build = String(source[buildStart..<source.index(before: source.endIndex)])
            return formatted(
                localized("format.version"),
                arguments: [version, build]
            )
        }

        if source.hasPrefix("Journal by JPH Systems, ") {
            let value = String(source.dropFirst("Journal by JPH Systems, ".count))
            return formatted(
                localized("format.journalVersion"),
                arguments: [value]
            )
        }

        if source.hasPrefix("Synced ") {
            return formatted(
                localized("format.synced"),
                arguments: [String(source.dropFirst("Synced ".count))]
            )
        }

        if source.hasPrefix("Next prompt arrives at "),
           source.hasSuffix(".") {
            let value = source
                .dropFirst("Next prompt arrives at ".count)
                .dropLast()
            return formatted(
                localized("format.nextPrompt"),
                arguments: [String(value)]
            )
        }

        if source.hasPrefix("Added to "),
           source.hasSuffix(".") {
            let value = source.dropFirst("Added to ".count).dropLast()
            return formatted(
                localized("format.addedTo"),
                arguments: [String(value)]
            )
        }

        if let count = leadingInteger(in: source) {
            if source == "\(count) entries" {
                let key = count == 1 ? "count.entry.one" : "count.entry.other"
                return formatted(localized(key), arguments: ["\(count)"])
            }

            if source == "\(count) words" {
                let key = count == 1 ? "count.word.one" : "count.word.other"
                return formatted(localized(key), arguments: ["\(count)"])
            }

            if source == "\(count) photos" {
                let key = count == 1 ? "count.photo.one" : "count.photo.other"
                return formatted(localized(key), arguments: ["\(count)"])
            }
        }

        if let summary = parseEntrySummary(source) {
            return formatted(
                localized("format.entrySummary"),
                arguments: ["\(summary.entries)", "\(summary.words)"]
            )
        }

        for prefix in dynamicPrefixes {
            guard source.hasPrefix(prefix.english) else { continue }
            let remainder = String(source.dropFirst(prefix.english.count))
            return formatted(
                localized(prefix.key),
                arguments: [remainder]
            )
        }

        return nil
    }

    private static func leadingInteger(in value: String) -> Int? {
        let digits = value.prefix { $0.isNumber }
        return Int(digits)
    }

    private static func parseEntrySummary(
        _ value: String
    ) -> (entries: Int, words: Int)? {
        let parts = value.split(separator: " ")
        guard parts.count >= 6,
              let entries = Int(parts[0]),
              let words = Int(parts[3]),
              value.hasSuffix("written so far.") else {
            return nil
        }

        return (entries, words)
    }

    private static func formatted(
        _ template: String,
        arguments: [String]
    ) -> String {
        var result = template

        for argument in arguments {
            guard let range = result.range(of: "%@") else { break }
            result.replaceSubrange(range, with: argument)
        }

        return result
    }

    private static let dynamicPrefixes: [(english: String, key: String)] = [
        ("Could not schedule the prompt: ", "format.scheduleError"),
        ("Could not save the event: ", "format.eventError"),
        ("Could not save the reminder: ", "format.reminderError"),
        ("Could not start recording: ", "format.recordingError"),
        ("Calendar access could not be requested: ", "format.calendarRequestError"),
        ("Reminders access could not be requested: ", "format.remindersRequestError")
    ]

    private static let catalogRows = """
Journal§Journal§Dagboek§Journal§Tagebuch§Diario§Diario§Diário§日记§ジャーナル§اليوميات
About§About§Over§À propos§Über§Acerca de§Informazioni§Acerca de§关于§このアプリについて§حول
Done§Done§Gereed§Terminé§Fertig§Listo§Fine§Concluído§完成§完了§تم
Cancel§Cancel§Annuleer§Annuler§Abbrechen§Cancelar§Annulla§Cancelar§取消§キャンセル§إلغاء
Save§Save§Bewaar§Enregistrer§Sichern§Guardar§Salva§Guardar§保存§保存§حفظ
OK§OK§OK§OK§OK§Aceptar§OK§OK§好§OK§حسنًا
Note§Note§Opmerking§Remarque§Hinweis§Nota§Nota§Nota§提示§お知らせ§ملاحظة
Working…§Working…§Bezig…§Traitement…§Wird ausgeführt…§Procesando…§Operazione in corso…§A processar…§处理中…§処理中…§جارٍ العمل…
Requesting…§Requesting…§Aanvragen…§Demande en cours…§Wird angefragt…§Solicitando…§Richiesta in corso…§A pedir…§正在请求…§リクエスト中…§جارٍ الطلب…
Open Settings§Open Settings§Open Instellingen§Ouvrir Réglages§Einstellungen öffnen§Abrir Ajustes§Apri Impostazioni§Abrir Definições§打开设置§設定を開く§فتح الإعدادات
Try Again§Try Again§Probeer opnieuw§Réessayer§Erneut versuchen§Intentar de nuevo§Riprova§Tentar novamente§重试§もう一度試す§حاول مرة أخرى
Allow§Allow§Sta toe§Autoriser§Erlauben§Permitir§Consenti§Permitir§允许§許可§سماح
Allowed§Allowed§Toegestaan§Autorisé§Erlaubt§Permitido§Consentito§Permitido§已允许§許可済み§مسموح
Not requested§Not requested§Niet aangevraagd§Non demandé§Nicht angefragt§No solicitado§Non richiesto§Não pedido§未请求§未リクエスト§لم يُطلب
Off in Settings§Off in Settings§Uit in Instellingen§Désactivé dans Réglages§In Einstellungen deaktiviert§Desactivado en Ajustes§Disattivato in Impostazioni§Desativado nas Definições§已在设置中关闭§設定でオフ§متوقف في الإعدادات
Restricted on this device§Restricted on this device§Beperkt op dit apparaat§Restreint sur cet appareil§Auf diesem Gerät eingeschränkt§Restringido en este dispositivo§Limitato su questo dispositivo§Restrito neste dispositivo§此设备上受限§このデバイスでは制限されています§مقيّد على هذا الجهاز
Show§Show§Toon§Afficher§Anzeigen§Mostrar§Mostra§Mostrar§显示§表示§عرض
At a glance§At a glance§In één oogopslag§En un coup d’œil§Auf einen Blick§De un vistazo§A colpo d’occhio§Em resumo§概览§概要§لمحة سريعة
Entries§Entries§Notities§Entrées§Einträge§Entradas§Voci§Entradas§条目§記録§الإدخالات
Words written§Words written§Geschreven woorden§Mots écrits§Geschriebene Wörter§Palabras escritas§Parole scritte§Palavras escritas§已写字数§執筆語数§الكلمات المكتوبة
Storage§Storage§Opslag§Stockage§Speicher§Almacenamiento§Archiviazione§Armazenamento§存储§ストレージ§التخزين
Setup§Setup§Instellen§Configuration§Einrichtung§Configuración§Configurazione§Configuração§设置§設定§الإعداد
About Journal§About Journal§Over Dagboek§À propos de Journal§Über Tagebuch§Acerca de Diario§Informazioni su Diario§Acerca do Diário§关于日记§ジャーナルについて§حول اليوميات
A private page for today§A private page for today§Een privépagina voor vandaag§Une page privée pour aujourd’hui§Eine private Seite für heute§Una página privada para hoy§Una pagina privata per oggi§Uma página privada para hoje§今天的私人页面§今日のためのプライベートなページ§صفحة خاصة لهذا اليوم
Journal is opening§Journal is opening§Dagboek wordt geopend§Journal s’ouvre§Tagebuch wird geöffnet§Diario se está abriendo§Diario si sta aprendo§O Diário está a abrir§日记正在打开§ジャーナルを開いています§جارٍ فتح اليوميات
All entries§All entries§Alle notities§Toutes les entrées§Alle Einträge§Todas las entradas§Tutte le voci§Todas as entradas§所有条目§すべての記録§كل الإدخالات
Last 7 days§Last 7 days§Laatste 7 dagen§7 derniers jours§Letzte 7 Tage§Últimos 7 días§Ultimi 7 giorni§Últimos 7 dias§最近 7 天§過去7日間§آخر 7 أيام
Grateful§Grateful§Dankbaar§Reconnaissant§Dankbar§Agradecido§Grato§Grato§感恩§感謝§ممتن
Steady§Steady§Evenwichtig§Stable§Ausgeglichen§Estable§Stabile§Estável§平稳§穏やか§متوازن
Curious§Curious§Nieuwsgierig§Curieux§Neugierig§Curioso§Curioso§Curioso§好奇§好奇§فضولي
Energized§Energized§Energiek§Énergique§Energiegeladen§Con energía§Energico§Energético§精力充沛§活力十分§مفعم بالطاقة
Tired§Tired§Moe§Fatigué§Müde§Cansado§Stanco§Cansado§疲惫§疲れた§متعب
Heavy§Heavy§Zwaar§Lourd§Bedrückt§Abatido§Appesantito§Pesado§沉重§重い§مثقل
Untitled entry§Untitled entry§Notitie zonder titel§Entrée sans titre§Eintrag ohne Titel§Entrada sin título§Voce senza titolo§Entrada sem título§无标题条目§無題の記録§إدخال بلا عنوان
Photo entry§Photo entry§Fotonotitie§Entrée photo§Fotoeintrag§Entrada con foto§Voce con foto§Entrada com fotografia§照片条目§写真の記録§إدخال بصورة
What held most of your attention today?§What held most of your attention today?§Wat hield vandaag het meest je aandacht vast?§Qu’est-ce qui a le plus retenu votre attention aujourd’hui ?§Was hat heute deine Aufmerksamkeit am meisten beansprucht?§¿Qué ocupó más tu atención hoy?§Che cosa ha attirato maggiormente la tua attenzione oggi?§O que mais prendeu a sua atenção hoje?§今天什么最吸引你的注意？§今日は何に最も意識が向きましたか？§ما الذي استحوذ على معظم انتباهك اليوم؟
Which small thing went better than you expected?§Which small thing went better than you expected?§Welk klein ding ging beter dan je verwachtte?§Quelle petite chose s’est mieux passée que prévu ?§Welche Kleinigkeit lief besser als erwartet?§¿Qué pequeña cosa salió mejor de lo esperado?§Quale piccola cosa è andata meglio del previsto?§Que pequena coisa correu melhor do que esperava?§哪件小事比你预期的更顺利？§予想よりうまくいった小さなことは何ですか？§ما الشيء الصغير الذي سار أفضل مما توقعت؟
Who did you talk to, and what stayed with you?§Who did you talk to, and what stayed with you?§Met wie sprak je, en wat is je bijgebleven?§À qui avez-vous parlé, et qu’en avez-vous retenu ?§Mit wem hast du gesprochen, und was ist dir geblieben?§¿Con quién hablaste y qué se quedó contigo?§Con chi hai parlato e che cosa ti è rimasto?§Com quem falou e o que ficou consigo?§你和谁交谈了，什么让你印象深刻？§誰と話し、何が心に残りましたか？§مع من تحدثت، وما الذي بقي عالقًا في ذهنك؟
What would you like tomorrow to feel like?§What would you like tomorrow to feel like?§Hoe zou je willen dat morgen voelt?§Comment aimeriez-vous vous sentir demain ?§Wie soll sich morgen anfühlen?§¿Cómo te gustaría que se sintiera el día de mañana?§Come vorresti che fosse domani?§Como gostaria que fosse o dia de amanhã?§你希望明天是什么感觉？§明日をどのように感じたいですか？§كيف تود أن يكون شعور الغد؟
What did you learn that you did not know this morning?§What did you learn that you did not know this morning?§Wat heb je geleerd dat je vanochtend nog niet wist?§Qu’avez-vous appris que vous ignoriez ce matin ?§Was hast du gelernt, das du heute Morgen noch nicht wusstest?§¿Qué aprendiste que no sabías esta mañana?§Che cosa hai imparato che non sapevi stamattina?§O que aprendeu que não sabia esta manhã?§你学到了什么早上还不知道的事？§今朝は知らなかったことで、何を学びましたか？§ما الذي تعلمته ولم تكن تعرفه هذا الصباح؟
Where did you spend your energy today?§Where did you spend your energy today?§Waaraan heb je vandaag je energie besteed?§À quoi avez-vous consacré votre énergie aujourd’hui ?§Wofür hast du heute deine Energie eingesetzt?§¿En qué gastaste tu energía hoy?§Dove hai speso le tue energie oggi?§Onde gastou a sua energia hoje?§今天你把精力花在了哪里？§今日は何にエネルギーを使いましたか？§أين أنفقت طاقتك اليوم؟
What are you carrying that you could set down?§What are you carrying that you could set down?§Wat draag je mee dat je zou kunnen loslaten?§Que portez-vous dont vous pourriez vous défaire ?§Was trägst du mit dir, das du loslassen könntest?§¿Qué estás cargando que podrías soltar?§Che cosa stai portando con te e potresti lasciare andare?§O que está a carregar que poderia deixar para trás?§你背负着什么可以放下？§抱えているもののうち、手放せるものは何ですか？§ما الذي تحمله ويمكنك أن تضعه جانبًا؟
New entry§New entry§Nieuwe notitie§Nouvelle entrée§Neuer Eintrag§Nueva entrada§Nuova voce§Nova entrada§新建条目§新しい記録§إدخال جديد
Edit entry§Edit entry§Notitie bewerken§Modifier l’entrée§Eintrag bearbeiten§Editar entrada§Modifica voce§Editar entrada§编辑条目§記録を編集§تعديل الإدخال
Edit Entry§Edit Entry§Notitie bewerken§Modifier l’entrée§Eintrag bearbeiten§Editar entrada§Modifica voce§Editar entrada§编辑条目§記録を編集§تعديل الإدخال
Search entries§Search entries§Notities zoeken§Rechercher des entrées§Einträge suchen§Buscar entradas§Cerca voci§Pesquisar entradas§搜索条目§記録を検索§البحث في الإدخالات
Filter entries§Filter entries§Notities filteren§Filtrer les entrées§Einträge filtern§Filtrar entradas§Filtra voci§Filtrar entradas§筛选条目§記録を絞り込む§تصفية الإدخالات
More§More§Meer§Plus§Mehr§Más§Altro§Mais§更多§その他§المزيد
More options§More options§Meer opties§Plus d’options§Weitere Optionen§Más opciones§Altre opzioni§Mais opções§更多选项§その他のオプション§خيارات إضافية
Check storage§Check storage§Opslag controleren§Vérifier le stockage§Speicher prüfen§Comprobar almacenamiento§Controlla archiviazione§Verificar armazenamento§检查存储§ストレージを確認§التحقق من التخزين
No entries yet§No entries yet§Nog geen notities§Aucune entrée§Noch keine Einträge§Aún no hay entradas§Ancora nessuna voce§Ainda não há entradas§还没有条目§まだ記録がありません§لا توجد إدخالات بعد
Write about today, attach a photo, or record a voice note. Everything stays private on your device.§Write about today, attach a photo, or record a voice note. Everything stays private on your device.§Schrijf over vandaag, voeg een foto toe of neem een spraaknotitie op. Alles blijft privé op je apparaat.§Écrivez sur votre journée, joignez une photo ou enregistrez une note vocale. Tout reste privé sur votre appareil.§Schreibe über den heutigen Tag, füge ein Foto hinzu oder nimm eine Sprachnotiz auf. Alles bleibt privat auf deinem Gerät.§Escribe sobre el día de hoy, adjunta una foto o graba una nota de voz. Todo permanece privado en tu dispositivo.§Scrivi della giornata, allega una foto o registra una nota vocale. Tutto resta privato sul tuo dispositivo.§Escreva sobre o dia de hoje, anexe uma fotografia ou grave uma nota de voz. Tudo permanece privado no seu dispositivo.§记录今天、添加照片或录制语音笔记。所有内容都私密保存在你的设备上。§今日について書いたり、写真を添付したり、音声メモを録音したりできます。すべてデバイス内で非公開に保たれます。§اكتب عن يومك، أو أرفق صورة، أو سجّل ملاحظة صوتية. يبقى كل شيء خاصًا على جهازك.
Write today's entry§Write today's entry§Schrijf de notitie van vandaag§Écrire l’entrée du jour§Heutigen Eintrag schreiben§Escribir la entrada de hoy§Scrivi la voce di oggi§Escrever a entrada de hoje§写下今天的条目§今日の記録を書く§اكتب إدخال اليوم
Nothing matches§Nothing matches§Niets gevonden§Aucun résultat§Keine Treffer§No hay coincidencias§Nessun risultato§Sem resultados§没有匹配项§一致するものがありません§لا توجد نتائج مطابقة
No entries match this filter or search.§No entries match this filter or search.§Geen notities komen overeen met dit filter of deze zoekopdracht.§Aucune entrée ne correspond à ce filtre ou à cette recherche.§Keine Einträge entsprechen diesem Filter oder der Suche.§Ninguna entrada coincide con este filtro o búsqueda.§Nessuna voce corrisponde al filtro o alla ricerca.§Nenhuma entrada corresponde a este filtro ou pesquisa.§没有条目符合此筛选条件或搜索。§このフィルターまたは検索に一致する記録はありません。§لا توجد إدخالات تطابق عامل التصفية أو البحث.
Show all entries§Show all entries§Toon alle notities§Afficher toutes les entrées§Alle Einträge anzeigen§Mostrar todas las entradas§Mostra tutte le voci§Mostrar todas as entradas§显示所有条目§すべての記録を表示§عرض كل الإدخالات
Today's prompt§Today's prompt§Vraag van vandaag§Question du jour§Heutiger Impuls§Pregunta de hoy§Spunto di oggi§Pergunta de hoje§今日提示§今日のお題§سؤال اليوم
Write§Write§Schrijf§Écrire§Schreiben§Escribir§Scrivi§Escrever§书写§書く§اكتب
Opens this entry for editing§Opens this entry for editing§Opent deze notitie om te bewerken§Ouvre cette entrée pour la modifier§Öffnet diesen Eintrag zum Bearbeiten§Abre esta entrada para editarla§Apre questa voce per modificarla§Abre esta entrada para edição§打开此条目进行编辑§この記録を編集用に開きます§يفتح هذا الإدخال للتعديل
Photos§Photos§Foto's§Photos§Fotos§Fotos§Foto§Fotografias§照片§写真§الصور
Choose photos§Choose photos§Kies foto's§Choisir des photos§Fotos auswählen§Elegir fotos§Scegli foto§Escolher fotografias§选择照片§写真を選択§اختيار الصور
Take photo§Take photo§Maak foto§Prendre une photo§Foto aufnehmen§Hacer foto§Scatta foto§Tirar fotografia§拍照§写真を撮る§التقاط صورة
No camera§No camera§Geen camera§Aucun appareil photo§Keine Kamera§Sin cámara§Nessuna fotocamera§Sem câmara§无相机§カメラなし§لا توجد كاميرا
This device has no camera available.§This device has no camera available.§Dit apparaat heeft geen beschikbare camera.§Cet appareil ne dispose d’aucun appareil photo.§Auf diesem Gerät ist keine Kamera verfügbar.§Este dispositivo no tiene cámara disponible.§Su questo dispositivo non è disponibile una fotocamera.§Este dispositivo não tem uma câmara disponível.§此设备没有可用的相机。§このデバイスには利用可能なカメラがありません。§لا تتوفر كاميرا على هذا الجهاز.
Camera access is off§Camera access is off§Cameratoegang is uitgeschakeld§L’accès à l’appareil photo est désactivé§Kamerazugriff ist deaktiviert§El acceso a la cámara está desactivado§L’accesso alla fotocamera è disattivato§O acesso à câmara está desativado§相机访问已关闭§カメラへのアクセスがオフです§تم إيقاف الوصول إلى الكاميرا
Allow camera access in Settings to take photos for your entries.§Allow camera access in Settings to take photos for your entries.§Sta cameratoegang toe in Instellingen om foto's voor je notities te maken.§Autorisez l’accès à l’appareil photo dans Réglages pour prendre des photos pour vos entrées.§Erlaube den Kamerazugriff in den Einstellungen, um Fotos für deine Einträge aufzunehmen.§Permite el acceso a la cámara en Ajustes para hacer fotos para tus entradas.§Consenti l’accesso alla fotocamera in Impostazioni per scattare foto per le tue voci.§Permita o acesso à câmara nas Definições para tirar fotografias para as suas entradas.§请在设置中允许相机访问，以便为条目拍照。§記録用の写真を撮るには、設定でカメラへのアクセスを許可してください。§اسمح بالوصول إلى الكاميرا في الإعدادات لالتقاط صور لإدخالاتك.
Photo not saved§Photo not saved§Foto niet opgeslagen§Photo non enregistrée§Foto nicht gespeichert§Foto no guardada§Foto non salvata§Fotografia não guardada§照片未保存§写真を保存できませんでした§لم يتم حفظ الصورة
Journal could not save one of the chosen photos.§Journal could not save one of the chosen photos.§Dagboek kon een van de gekozen foto's niet opslaan.§Journal n’a pas pu enregistrer l’une des photos choisies.§Tagebuch konnte eines der ausgewählten Fotos nicht speichern.§Diario no pudo guardar una de las fotos seleccionadas.§Diario non ha potuto salvare una delle foto selezionate.§O Diário não conseguiu guardar uma das fotografias escolhidas.§日记无法保存其中一张所选照片。§選択した写真の1枚を保存できませんでした。§تعذّر على اليوميات حفظ إحدى الصور المختارة.
Remove photo§Remove photo§Foto verwijderen§Supprimer la photo§Foto entfernen§Eliminar foto§Rimuovi foto§Remover fotografia§移除照片§写真を削除§إزالة الصورة
Voice note§Voice note§Spraaknotitie§Note vocale§Sprachnotiz§Nota de voz§Nota vocale§Nota de voz§语音笔记§音声メモ§ملاحظة صوتية
Record§Record§Neem op§Enregistrer§Aufnehmen§Grabar§Registra§Gravar§录音§録音§تسجيل
Stop§Stop§Stop§Arrêter§Stopp§Detener§Interrompi§Parar§停止§停止§إيقاف
Play§Play§Speel af§Lire§Abspielen§Reproducir§Riproduci§Reproduzir§播放§再生§تشغيل
Pause§Pause§Pauzeer§Pause§Pause§Pausa§Pausa§Pausa§暂停§一時停止§إيقاف مؤقت
Remove§Remove§Verwijder§Supprimer§Entfernen§Eliminar§Rimuovi§Remover§移除§削除§إزالة
Microphone is off§Microphone is off§Microfoon is uitgeschakeld§Le microphone est désactivé§Mikrofon ist deaktiviert§El micrófono está desactivado§Il microfono è disattivato§O microfone está desativado§麦克风已关闭§マイクがオフです§تم إيقاف الميكروفون
Microphone access is off. Turn it on in Settings to record a voice note.§Microphone access is off. Turn it on in Settings to record a voice note.§Microfoontoegang is uitgeschakeld. Schakel deze in via Instellingen om een spraaknotitie op te nemen.§L’accès au microphone est désactivé. Activez-le dans Réglages pour enregistrer une note vocale.§Der Mikrofonzugriff ist deaktiviert. Aktiviere ihn in den Einstellungen, um eine Sprachnotiz aufzunehmen.§El acceso al micrófono está desactivado. Actívalo en Ajustes para grabar una nota de voz.§L’accesso al microfono è disattivato. Attivalo in Impostazioni per registrare una nota vocale.§O acesso ao microfone está desativado. Ative-o nas Definições para gravar uma nota de voz.§麦克风访问已关闭。请在设置中将其打开以录制语音笔记。§マイクへのアクセスがオフです。音声メモを録音するには設定でオンにしてください。§تم إيقاف الوصول إلى الميكروفون. فعّله في الإعدادات لتسجيل ملاحظة صوتية.
Speech recognition is off, so this note will not be transcribed.§Speech recognition is off, so this note will not be transcribed.§Spraakherkenning is uitgeschakeld, dus deze notitie wordt niet uitgeschreven.§La reconnaissance vocale est désactivée ; cette note ne sera donc pas transcrite.§Die Spracherkennung ist deaktiviert, daher wird diese Notiz nicht transkribiert.§El reconocimiento de voz está desactivado, por lo que esta nota no se transcribirá.§Il riconoscimento vocale è disattivato, quindi questa nota non verrà trascritta.§O reconhecimento de fala está desativado, pelo que esta nota não será transcrita.§语音识别已关闭，因此不会转写此笔记。§音声認識がオフのため、このメモは文字起こしされません。§تم إيقاف التعرّف على الكلام، لذلك لن يتم نسخ هذه الملاحظة.
Speech recognition is off, so this note has no text.§Speech recognition is off, so this note has no text.§Spraakherkenning is uitgeschakeld, dus deze notitie heeft geen tekst.§La reconnaissance vocale est désactivée ; cette note ne contient donc aucun texte.§Die Spracherkennung ist deaktiviert, daher enthält diese Notiz keinen Text.§El reconocimiento de voz está desactivado, por lo que esta nota no tiene texto.§Il riconoscimento vocale è disattivato, quindi questa nota non contiene testo.§O reconhecimento de fala está desativado, pelo que esta nota não tem texto.§语音识别已关闭，因此此笔记没有文本。§音声認識がオフのため、このメモにはテキストがありません。§تم إيقاف التعرّف على الكلام، لذلك لا تحتوي هذه الملاحظة على نص.
No speech was recognized in this note.§No speech was recognized in this note.§Er is geen spraak herkend in deze notitie.§Aucune parole n’a été reconnue dans cette note.§In dieser Notiz wurde keine Sprache erkannt.§No se reconoció ninguna voz en esta nota.§Non è stato riconosciuto alcun parlato in questa nota.§Não foi reconhecida fala nesta nota.§此笔记中未识别到语音。§このメモでは音声を認識できませんでした。§لم يتم التعرّف على أي كلام في هذه الملاحظة.
The microphone did not start recording.§The microphone did not start recording.§De microfoon begon niet met opnemen.§Le microphone n’a pas commencé l’enregistrement.§Das Mikrofon hat die Aufnahme nicht gestartet.§El micrófono no empezó a grabar.§Il microfono non ha avviato la registrazione.§O microfone não iniciou a gravação.§麦克风未开始录音。§マイクで録音を開始できませんでした。§لم يبدأ الميكروفون بالتسجيل.
Could not play this note.§Could not play this note.§Deze notitie kon niet worden afgespeeld.§Impossible de lire cette note.§Diese Notiz konnte nicht abgespielt werden.§No se pudo reproducir esta nota.§Impossibile riprodurre questa nota.§Não foi possível reproduzir esta nota.§无法播放此笔记。§このメモを再生できませんでした。§تعذّر تشغيل هذه الملاحظة.
A title, if you want one§A title, if you want one§Een titel, als je wilt§Un titre, si vous le souhaitez§Ein Titel, wenn du möchtest§Un título, si quieres§Un titolo, se vuoi§Um título, se quiser§标题（可选）§タイトル（任意）§عنوان، إن أردت
What happened today?§What happened today?§Wat is er vandaag gebeurd?§Que s’est-il passé aujourd’hui ?§Was ist heute passiert?§¿Qué pasó hoy?§Che cosa è successo oggi?§O que aconteceu hoje?§今天发生了什么？§今日は何がありましたか？§ماذا حدث اليوم؟
Send it somewhere§Send it somewhere§Stuur het ergens naartoe§Envoyer ailleurs§Weitergeben§Enviarlo a otro lugar§Invia altrove§Enviar para outro lugar§发送到其他位置§別の場所へ送る§أرسله إلى مكان آخر
Add to calendar§Add to calendar§Voeg toe aan agenda§Ajouter au calendrier§Zum Kalender hinzufügen§Añadir al calendario§Aggiungi al calendario§Adicionar ao calendário§添加到日历§カレンダーに追加§إضافة إلى التقويم
Add reminder§Add reminder§Voeg herinnering toe§Ajouter un rappel§Erinnerung hinzufügen§Añadir recordatorio§Aggiungi promemoria§Adicionar lembrete§添加提醒事项§リマインダーを追加§إضافة تذكير
Delete entry§Delete entry§Notitie verwijderen§Supprimer l’entrée§Eintrag löschen§Eliminar entrada§Elimina voce§Eliminar entrada§删除条目§記録を削除§حذف الإدخال
Delete this entry?§Delete this entry?§Deze notitie verwijderen?§Supprimer cette entrée ?§Diesen Eintrag löschen?§¿Eliminar esta entrada?§Eliminare questa voce?§Eliminar esta entrada?§删除此条目？§この記録を削除しますか？§حذف هذا الإدخال؟
Keep it§Keep it§Bewaar deze§Conserver§Behalten§Conservar§Conserva§Manter§保留§残す§الاحتفاظ به
The words, photos and voice note in this entry are removed from this device.§The words, photos and voice note in this entry are removed from this device.§De tekst, foto's en spraaknotitie in deze notitie worden van dit apparaat verwijderd.§Les mots, les photos et la note vocale de cette entrée seront supprimés de cet appareil.§Text, Fotos und Sprachnotiz dieses Eintrags werden von diesem Gerät entfernt.§Las palabras, fotos y la nota de voz de esta entrada se eliminarán de este dispositivo.§Il testo, le foto e la nota vocale di questa voce verranno rimossi dal dispositivo.§As palavras, fotografias e a nota de voz desta entrada serão removidas deste dispositivo.§此条目中的文字、照片和语音笔记将从此设备移除。§この記録の文章、写真、音声メモがこのデバイスから削除されます。§ستتم إزالة الكلمات والصور والملاحظة الصوتية في هذا الإدخال من هذا الجهاز.
Make Journal yours§Make Journal yours§Maak Dagboek persoonlijk§Personnalisez Journal§Tagebuch anpassen§Personaliza Diario§Personalizza Diario§Personalize o Diário§个性化你的日记§自分らしいジャーナルに§اجعل اليوميات تناسبك
Choose what appears on the timeline, how calendar actions work, and which optional features Journal can access.§Choose what appears on the timeline, how calendar actions work, and which optional features Journal can access.§Kies wat op de tijdlijn verschijnt, hoe agenda-acties werken en welke optionele functies Dagboek mag gebruiken.§Choisissez ce qui apparaît dans la chronologie, le fonctionnement des actions de calendrier et les fonctions facultatives accessibles à Journal.§Lege fest, was in der Zeitleiste erscheint, wie Kalenderaktionen funktionieren und auf welche optionalen Funktionen Tagebuch zugreifen darf.§Elige qué aparece en la cronología, cómo funcionan las acciones del calendario y a qué funciones opcionales puede acceder Diario.§Scegli cosa mostrare nella cronologia, come funzionano le azioni del calendario e a quali funzioni facoltative può accedere Diario.§Escolha o que aparece na cronologia, como funcionam as ações do calendário e a que funcionalidades opcionais o Diário pode aceder.§选择时间线中显示的内容、日历操作方式以及日记可以访问的可选功能。§タイムラインに表示する内容、カレンダー操作の方法、ジャーナルが利用できる任意機能を選択します。§اختر ما يظهر في الخط الزمني، وكيف تعمل إجراءات التقويم، والميزات الاختيارية التي يمكن لليوميات الوصول إليها.
Language§Language§Taal§Langue§Sprache§Idioma§Lingua§Idioma§语言§言語§اللغة
App language§App language§App-taal§Langue de l’app§App-Sprache§Idioma de la app§Lingua dell’app§Idioma da aplicação§应用语言§アプリの言語§لغة التطبيق
Journal updates immediately when you choose a language. Arabic also uses a right-to-left layout.§Journal updates immediately when you choose a language. Arabic also uses a right-to-left layout.§Dagboek wordt direct bijgewerkt wanneer je een taal kiest. Arabisch gebruikt ook een indeling van rechts naar links.§Journal se met immédiatement à jour lorsque vous choisissez une langue. L’arabe utilise également une disposition de droite à gauche.§Tagebuch wird sofort aktualisiert, wenn du eine Sprache auswählst. Arabisch verwendet außerdem ein Layout von rechts nach links.§Diario se actualiza inmediatamente al elegir un idioma. El árabe también utiliza un diseño de derecha a izquierda.§Diario si aggiorna immediatamente quando scegli una lingua. L’arabo usa anche un layout da destra a sinistra.§O Diário é atualizado imediatamente quando escolhe um idioma. O árabe também utiliza um esquema da direita para a esquerda.§选择语言后，日记会立即更新。阿拉伯语还会使用从右到左的布局。§言語を選択するとジャーナルはすぐに更新されます。アラビア語では右から左のレイアウトも使用されます。§يتم تحديث اليوميات فور اختيار اللغة. وتستخدم العربية أيضًا تخطيطًا من اليمين إلى اليسار.
The language selection is saved on this device and syncs through iCloud when it is available.§The language selection is saved on this device and syncs through iCloud when it is available.§De taalkeuze wordt op dit apparaat bewaard en via iCloud gesynchroniseerd wanneer dat beschikbaar is.§Le choix de la langue est enregistré sur cet appareil et synchronisé via iCloud lorsqu’il est disponible.§Die Sprachauswahl wird auf diesem Gerät gespeichert und über iCloud synchronisiert, wenn es verfügbar ist.§La selección de idioma se guarda en este dispositivo y se sincroniza mediante iCloud cuando está disponible.§La lingua scelta viene salvata sul dispositivo e sincronizzata tramite iCloud quando disponibile.§A seleção de idioma é guardada neste dispositivo e sincronizada através do iCloud quando disponível.§语言选择会保存在此设备上，并在 iCloud 可用时同步。§言語の選択はこのデバイスに保存され、iCloudが利用可能な場合は同期されます。§يتم حفظ اختيار اللغة على هذا الجهاز ومزامنته عبر iCloud عند توفره.
Show today's writing prompt§Show today's writing prompt§Toon de schrijfvraag van vandaag§Afficher la question du jour§Heutigen Schreibimpuls anzeigen§Mostrar la pregunta de hoy§Mostra lo spunto di oggi§Mostrar a pergunta de hoje§显示今日写作提示§今日のお題を表示§عرض سؤال الكتابة لليوم
Show entry counts under dates§Show entry counts under dates§Toon aantallen onder datums§Afficher le nombre d’entrées sous les dates§Anzahl der Einträge unter Datumsangaben anzeigen§Mostrar el número de entradas bajo las fechas§Mostra il numero di voci sotto le date§Mostrar contagens de entradas sob as datas§在日期下显示条目数量§日付の下に記録数を表示§عرض عدد الإدخالات أسفل التواريخ
Timeline when Journal opens§Timeline when Journal opens§Tijdlijn bij het openen§Chronologie à l’ouverture§Zeitleiste beim Öffnen§Cronología al abrir Diario§Cronologia all’apertura§Cronologia ao abrir o Diário§打开日记时的时间线§起動時のタイムライン§الخط الزمني عند فتح اليوميات
These preferences are saved on this device and sync through iCloud when it is available.§These preferences are saved on this device and sync through iCloud when it is available.§Deze voorkeuren worden op dit apparaat bewaard en via iCloud gesynchroniseerd wanneer dat beschikbaar is.§Ces préférences sont enregistrées sur cet appareil et synchronisées via iCloud lorsqu’il est disponible.§Diese Einstellungen werden auf diesem Gerät gespeichert und über iCloud synchronisiert, wenn es verfügbar ist.§Estas preferencias se guardan en este dispositivo y se sincronizan mediante iCloud cuando está disponible.§Queste preferenze vengono salvate sul dispositivo e sincronizzate tramite iCloud quando disponibile.§Estas preferências são guardadas neste dispositivo e sincronizadas através do iCloud quando disponível.§这些偏好设置会保存在此设备上，并在 iCloud 可用时同步。§これらの設定はこのデバイスに保存され、iCloudが利用可能な場合は同期されます。§يتم حفظ هذه التفضيلات على هذا الجهاز ومزامنتها عبر iCloud عند توفره.
Daily prompt§Daily prompt§Dagelijkse vraag§Question quotidienne§Täglicher Impuls§Pregunta diaria§Spunto giornaliero§Pergunta diária§每日提示§毎日のお題§السؤال اليومي
Remind me once a day§Remind me once a day§Herinner me één keer per dag§Me le rappeler une fois par jour§Einmal täglich erinnern§Recordarme una vez al día§Ricordamelo una volta al giorno§Lembrar uma vez por dia§每天提醒我一次§1日1回通知§ذكّرني مرة يوميًا
Reminder time§Reminder time§Tijd van herinnering§Heure du rappel§Erinnerungszeit§Hora del recordatorio§Ora del promemoria§Hora do lembrete§提醒时间§通知時刻§وقت التذكير
Time§Time§Tijd§Heure§Zeit§Hora§Ora§Hora§时间§時刻§الوقت
Notifications are off for Journal. Turn them on in Settings to receive the daily prompt.§Notifications are off for Journal. Turn them on in Settings to receive the daily prompt.§Meldingen voor Dagboek zijn uitgeschakeld. Schakel ze in via Instellingen om de dagelijkse vraag te ontvangen.§Les notifications de Journal sont désactivées. Activez-les dans Réglages pour recevoir la question quotidienne.§Mitteilungen für Tagebuch sind deaktiviert. Aktiviere sie in den Einstellungen, um den täglichen Impuls zu erhalten.§Las notificaciones de Diario están desactivadas. Actívalas en Ajustes para recibir la pregunta diaria.§Le notifiche di Diario sono disattivate. Attivale in Impostazioni per ricevere lo spunto giornaliero.§As notificações do Diário estão desativadas. Ative-as nas Definições para receber a pergunta diária.§日记通知已关闭。请在设置中将其打开以接收每日提示。§ジャーナルの通知がオフです。毎日のお題を受け取るには設定でオンにしてください。§تم إيقاف إشعارات اليوميات. فعّلها في الإعدادات لتلقي السؤال اليومي.
Notifications are off for Journal.§Notifications are off for Journal.§Meldingen voor Dagboek zijn uitgeschakeld.§Les notifications de Journal sont désactivées.§Mitteilungen für Tagebuch sind deaktiviert.§Las notificaciones de Diario están desactivadas.§Le notifiche di Diario sono disattivate.§As notificações do Diário estão desativadas.§日记通知已关闭。§ジャーナルの通知がオフです。§تم إيقاف إشعارات اليوميات.
Notification permission is requested only when you turn on the daily prompt. Journal also registers for remote notifications after permission is granted.§Notification permission is requested only when you turn on the daily prompt. Journal also registers for remote notifications after permission is granted.§Toestemming voor meldingen wordt alleen gevraagd wanneer je de dagelijkse vraag inschakelt. Na toestemming registreert Dagboek zich ook voor pushmeldingen.§L’autorisation des notifications n’est demandée que lorsque vous activez la question quotidienne. Journal s’inscrit également aux notifications distantes après autorisation.§Die Mitteilungsberechtigung wird erst angefragt, wenn du den täglichen Impuls aktivierst. Nach der Genehmigung registriert sich Tagebuch auch für Push-Mitteilungen.§El permiso de notificaciones solo se solicita al activar la pregunta diaria. Diario también se registra para notificaciones remotas después de conceder el permiso.§L’autorizzazione alle notifiche viene richiesta solo quando attivi lo spunto giornaliero. Dopo l’autorizzazione, Diario si registra anche per le notifiche remote.§A permissão de notificações só é pedida quando ativa a pergunta diária. O Diário também se regista para notificações remotas após a permissão ser concedida.§仅在你开启每日提示时请求通知权限。获得权限后，日记还会注册远程通知。§通知の許可は、毎日のお題をオンにしたときにのみ求められます。許可後、ジャーナルはリモート通知にも登録します。§لا يُطلب إذن الإشعارات إلا عند تشغيل السؤال اليومي. وتسجّل اليوميات أيضًا للإشعارات البعيدة بعد منح الإذن.
Calendar actions§Calendar actions§Agenda-acties§Actions de calendrier§Kalenderaktionen§Acciones del calendario§Azioni del calendario§Ações do calendário§日历操作§カレンダー操作§إجراءات التقويم
Calendar access§Calendar access§Agendatoegang§Accès au calendrier§Kalenderzugriff§Acceso al calendario§Accesso al calendario§Acesso ao calendário§日历访问§カレンダーへのアクセス§الوصول إلى التقويم
Add events only§Add events only§Alleen afspraken toevoegen§Ajouter uniquement des événements§Nur Ereignisse hinzufügen§Solo añadir eventos§Aggiungi solo eventi§Apenas adicionar eventos§仅添加日程§イベントの追加のみ§إضافة الأحداث فقط
Full calendar access§Full calendar access§Volledige agendatoegang§Accès complet au calendrier§Vollständiger Kalenderzugriff§Acceso completo al calendario§Accesso completo al calendario§Acesso completo ao calendário§完整日历访问§カレンダーへのフルアクセス§وصول كامل إلى التقويم
Journal can add an entry to your calendar without reading existing events.§Journal can add an entry to your calendar without reading existing events.§Dagboek kan een notitie aan je agenda toevoegen zonder bestaande afspraken te lezen.§Journal peut ajouter une entrée à votre calendrier sans lire les événements existants.§Tagebuch kann deinem Kalender einen Eintrag hinzufügen, ohne vorhandene Ereignisse zu lesen.§Diario puede añadir una entrada al calendario sin leer los eventos existentes.§Diario può aggiungere una voce al calendario senza leggere gli eventi esistenti.§O Diário pode adicionar uma entrada ao calendário sem ler os eventos existentes.§日记可以将条目添加到日历，而无需读取现有日程。§既存のイベントを読み取らずに、記録をカレンダーへ追加できます。§يمكن لليوميات إضافة إدخال إلى تقويمك دون قراءة الأحداث الموجودة.
Journal can access calendar events when you explicitly use a calendar action.§Journal can access calendar events when you explicitly use a calendar action.§Dagboek heeft toegang tot agenda-afspraken wanneer je bewust een agenda-actie gebruikt.§Journal peut accéder aux événements du calendrier lorsque vous utilisez explicitement une action de calendrier.§Tagebuch kann auf Kalenderereignisse zugreifen, wenn du ausdrücklich eine Kalenderaktion verwendest.§Diario puede acceder a los eventos del calendario cuando utilizas explícitamente una acción del calendario.§Diario può accedere agli eventi del calendario quando usi esplicitamente un’azione del calendario.§O Diário pode aceder aos eventos do calendário quando utiliza explicitamente uma ação do calendário.§当你明确使用日历操作时，日记可以访问日历日程。§カレンダー操作を明示的に使用したときに、カレンダーのイベントへアクセスできます。§يمكن لليوميات الوصول إلى أحداث التقويم عندما تستخدم إجراءً متعلقًا بالتقويم بشكل صريح.
Journal requests the selected level only when you add an entry to Calendar or explicitly allow it below.§Journal requests the selected level only when you add an entry to Calendar or explicitly allow it below.§Dagboek vraagt het gekozen toegangsniveau alleen wanneer je een notitie aan Agenda toevoegt of dit hieronder uitdrukkelijk toestaat.§Journal ne demande le niveau sélectionné que lorsque vous ajoutez une entrée au calendrier ou l’autorisez explicitement ci-dessous.§Tagebuch fragt die gewählte Zugriffsstufe erst an, wenn du einen Eintrag zum Kalender hinzufügst oder sie unten ausdrücklich erlaubst.§Diario solo solicita el nivel seleccionado al añadir una entrada al calendario o permitirlo explícitamente abajo.§Diario richiede il livello selezionato solo quando aggiungi una voce al calendario o lo consenti esplicitamente qui sotto.§O Diário só pede o nível selecionado quando adiciona uma entrada ao Calendário ou o permite explicitamente abaixo.§仅当你将条目添加到日历或在下方明确允许时，日记才会请求所选访问级别。§記録をカレンダーに追加するか、下で明示的に許可したときにのみ、選択したアクセスレベルを要求します。§لا تطلب اليوميات مستوى الوصول المحدد إلا عند إضافة إدخال إلى التقويم أو السماح به صراحة أدناه.
iCloud§iCloud§iCloud§iCloud§iCloud§iCloud§iCloud§iCloud§iCloud§iCloud§iCloud
Sync now§Sync now§Synchroniseer nu§Synchroniser§Jetzt synchronisieren§Sincronizar ahora§Sincronizza ora§Sincronizar agora§立即同步§今すぐ同期§المزامنة الآن
Entry text, entry details, and Journal preferences use private iCloud key-value storage. Photos and voice recordings stay on the device where they were added.§Entry text, entry details, and Journal preferences use private iCloud key-value storage. Photos and voice recordings stay on the device where they were added.§Notitietekst, details en voorkeuren gebruiken privé-opslag voor sleutelwaarden in iCloud. Foto's en spraakopnamen blijven op het apparaat waarop ze zijn toegevoegd.§Le texte, les détails des entrées et les préférences de Journal utilisent le stockage clé-valeur privé d’iCloud. Les photos et enregistrements vocaux restent sur l’appareil où ils ont été ajoutés.§Eintragstext, Details und Tagebuch-Einstellungen verwenden den privaten iCloud-Schlüsselwertspeicher. Fotos und Sprachaufnahmen bleiben auf dem Gerät, auf dem sie hinzugefügt wurden.§El texto, los detalles de las entradas y las preferencias de Diario utilizan el almacenamiento privado de clave-valor de iCloud. Las fotos y grabaciones de voz permanecen en el dispositivo donde se añadieron.§Il testo, i dettagli delle voci e le preferenze di Diario usano l’archiviazione privata chiave-valore di iCloud. Le foto e le registrazioni vocali restano sul dispositivo in cui sono state aggiunte.§O texto, os detalhes das entradas e as preferências do Diário utilizam o armazenamento privado de chave-valor do iCloud. As fotografias e gravações de voz permanecem no dispositivo onde foram adicionadas.§条目文字、条目详情和日记偏好设置使用私密的 iCloud 键值存储。照片和语音录音保留在添加它们的设备上。§記録の文章、詳細、ジャーナルの設定には、非公開のiCloudキーバリューストレージを使用します。写真と音声録音は追加したデバイスに残ります。§تستخدم نصوص الإدخالات وتفاصيلها وتفضيلات اليوميات مساحة تخزين المفاتيح والقيم الخاصة في iCloud. وتبقى الصور والتسجيلات الصوتية على الجهاز الذي أُضيفت منه.
Optional access§Optional access§Optionele toegang§Accès facultatif§Optionaler Zugriff§Acceso opcional§Accesso facoltativo§Acesso opcional§可选访问权限§任意のアクセス§وصول اختياري
Permissions are requested only after you choose Allow or use the related feature. Denied permissions can be changed in the Settings app.§Permissions are requested only after you choose Allow or use the related feature. Denied permissions can be changed in the Settings app.§Toestemmingen worden pas gevraagd nadat je Toestaan kiest of de bijbehorende functie gebruikt. Geweigerde toestemmingen kun je wijzigen in Instellingen.§Les autorisations ne sont demandées qu’après avoir choisi Autoriser ou utilisé la fonction correspondante. Les autorisations refusées peuvent être modifiées dans Réglages.§Berechtigungen werden erst angefragt, nachdem du Erlauben auswählst oder die zugehörige Funktion verwendest. Abgelehnte Berechtigungen können in den Einstellungen geändert werden.§Los permisos solo se solicitan después de elegir Permitir o usar la función relacionada. Los permisos denegados pueden cambiarse en Ajustes.§Le autorizzazioni vengono richieste solo dopo aver scelto Consenti o usato la funzione associata. Puoi modificare le autorizzazioni negate in Impostazioni.§As permissões só são pedidas depois de escolher Permitir ou utilizar a funcionalidade relacionada. As permissões recusadas podem ser alteradas nas Definições.§仅在你选择“允许”或使用相关功能后请求权限。被拒绝的权限可以在“设置”应用中更改。§「許可」を選ぶか関連機能を使用した後にのみ、アクセス許可を求めます。拒否した許可は設定アプリで変更できます。§لا تُطلب الأذونات إلا بعد اختيار السماح أو استخدام الميزة ذات الصلة. ويمكن تغيير الأذونات المرفوضة في تطبيق الإعدادات.
Camera§Camera§Camera§Appareil photo§Kamera§Cámara§Fotocamera§Câmara§相机§カメラ§الكاميرا
Microphone§Microphone§Microfoon§Microphone§Mikrofon§Micrófono§Microfono§Microfone§麦克风§マイク§الميكروفون
Speech Recognition§Speech Recognition§Spraakherkenning§Reconnaissance vocale§Spracherkennung§Reconocimiento de voz§Riconoscimento vocale§Reconhecimento de fala§语音识别§音声認識§التعرّف على الكلام
Calendar — Add Events§Calendar — Add Events§Agenda — afspraken toevoegen§Calendrier — Ajouter des événements§Kalender — Ereignisse hinzufügen§Calendario — Añadir eventos§Calendario — Aggiungi eventi§Calendário — Adicionar eventos§日历 — 添加日程§カレンダー — イベントを追加§التقويم — إضافة أحداث
Calendar — Full Access§Calendar — Full Access§Agenda — volledige toegang§Calendrier — Accès complet§Kalender — Vollständiger Zugriff§Calendario — Acceso completo§Calendario — Accesso completo§Calendário — Acesso completo§日历 — 完整访问§カレンダー — フルアクセス§التقويم — وصول كامل
Reminders§Reminders§Herinneringen§Rappels§Erinnerungen§Recordatorios§Promemoria§Lembretes§提醒事项§リマインダー§التذكيرات
Take a photo while writing an entry.§Take a photo while writing an entry.§Maak een foto terwijl je een notitie schrijft.§Prenez une photo pendant la rédaction d’une entrée.§Nimm beim Schreiben eines Eintrags ein Foto auf.§Haz una foto mientras escribes una entrada.§Scatta una foto mentre scrivi una voce.§Tire uma fotografia enquanto escreve uma entrada.§在撰写条目时拍照。§記録の作成中に写真を撮ります。§التقط صورة أثناء كتابة إدخال.
Record voice notes you choose to create.§Record voice notes you choose to create.§Neem spraaknotities op die je zelf maakt.§Enregistrez les notes vocales que vous choisissez de créer.§Nimm Sprachnotizen auf, die du erstellen möchtest.§Graba las notas de voz que decidas crear.§Registra le note vocali che scegli di creare.§Grave as notas de voz que decidir criar.§录制你选择创建的语音笔记。§自分で作成する音声メモを録音します。§سجّل الملاحظات الصوتية التي تختار إنشاءها.
Turn a recorded voice note into text.§Turn a recorded voice note into text.§Zet een opgenomen spraaknotitie om in tekst.§Transformez une note vocale enregistrée en texte.§Wandle eine aufgenommene Sprachnotiz in Text um.§Convierte una nota de voz grabada en texto.§Trasforma una nota vocale registrata in testo.§Converta uma nota de voz gravada em texto.§将录制的语音笔记转换为文本。§録音した音声メモをテキストに変換します。§حوّل ملاحظة صوتية مسجلة إلى نص.
Add journal entries as events without reading your calendar.§Add journal entries as events without reading your calendar.§Voeg notities als afspraken toe zonder je agenda te lezen.§Ajoutez des entrées comme événements sans lire votre calendrier.§Füge Tagebucheinträge als Ereignisse hinzu, ohne deinen Kalender zu lesen.§Añade entradas como eventos sin leer tu calendario.§Aggiungi voci come eventi senza leggere il calendario.§Adicione entradas como eventos sem ler o calendário.§在不读取日历的情况下将日记条目添加为日程。§カレンダーを読み取らずに記録をイベントとして追加します。§أضف إدخالات اليوميات كأحداث دون قراءة تقويمك.
Allow calendar access when you explicitly use calendar features.§Allow calendar access when you explicitly use calendar features.§Sta agendatoegang toe wanneer je bewust agendafuncties gebruikt.§Autorisez l’accès au calendrier lorsque vous utilisez explicitement ses fonctions.§Erlaube den Kalenderzugriff, wenn du ausdrücklich Kalenderfunktionen verwendest.§Permite el acceso al calendario cuando uses explícitamente sus funciones.§Consenti l’accesso al calendario quando usi esplicitamente le relative funzioni.§Permita o acesso ao calendário quando utilizar explicitamente as respetivas funcionalidades.§在你明确使用日历功能时允许访问日历。§カレンダー機能を明示的に使用したときにアクセスを許可します。§اسمح بالوصول إلى التقويم عند استخدام ميزاته بشكل صريح.
Add journal entries to a reminders list.§Add journal entries to a reminders list.§Voeg notities toe aan een herinneringenlijst.§Ajoutez des entrées à une liste de rappels.§Füge Tagebucheinträge zu einer Erinnerungsliste hinzu.§Añade entradas a una lista de recordatorios.§Aggiungi voci a un elenco di promemoria.§Adicione entradas a uma lista de lembretes.§将日记条目添加到提醒事项列表。§記録をリマインダーリストへ追加します。§أضف إدخالات اليوميات إلى قائمة تذكيرات.
Access was denied. You can enable it in Settings.§Access was denied. You can enable it in Settings.§Toegang is geweigerd. Je kunt deze inschakelen in Instellingen.§L’accès a été refusé. Vous pouvez l’activer dans Réglages.§Der Zugriff wurde verweigert. Du kannst ihn in den Einstellungen aktivieren.§Se denegó el acceso. Puedes activarlo en Ajustes.§L’accesso è stato negato. Puoi abilitarlo in Impostazioni.§O acesso foi recusado. Pode ativá-lo nas Definições.§访问被拒绝。你可以在设置中启用。§アクセスが拒否されました。設定で有効にできます。§تم رفض الوصول. يمكنك تمكينه في الإعدادات.
Access is restricted on this device.§Access is restricted on this device.§Toegang is beperkt op dit apparaat.§L’accès est restreint sur cet appareil.§Der Zugriff ist auf diesem Gerät eingeschränkt.§El acceso está restringido en este dispositivo.§L’accesso è limitato su questo dispositivo.§O acesso está restrito neste dispositivo.§此设备上的访问受限。§このデバイスではアクセスが制限されています。§الوصول مقيّد على هذا الجهاز.
Photo Library§Photo Library§Fotobibliotheek§Photothèque§Fotomediathek§Fototeca§Libreria foto§Fototeca§照片图库§写真ライブラリ§مكتبة الصور
Journal uses Apple's photo picker. You choose individual photos without granting broad library access.§Journal uses Apple's photo picker. You choose individual photos without granting broad library access.§Dagboek gebruikt de fotokiezer van Apple. Je kiest afzonderlijke foto's zonder brede toegang tot je bibliotheek te geven.§Journal utilise le sélecteur de photos d’Apple. Vous choisissez des photos individuelles sans accorder un accès étendu à la photothèque.§Tagebuch verwendet Apples Fotoauswahl. Du wählst einzelne Fotos aus, ohne umfassenden Zugriff auf deine Mediathek zu gewähren.§Diario utiliza el selector de fotos de Apple. Eliges fotos individuales sin conceder acceso amplio a la fototeca.§Diario usa il selettore foto di Apple. Puoi scegliere singole foto senza concedere un accesso esteso alla libreria.§O Diário utiliza o seletor de fotografias da Apple. Escolhe fotografias individuais sem conceder acesso amplo à fototeca.§日记使用 Apple 的照片选择器。你可以选择单张照片，而无需授予广泛的图库访问权限。§ジャーナルはAppleの写真ピッカーを使用します。ライブラリ全体へのアクセスを許可せず、個別の写真を選べます。§تستخدم اليوميات منتقي الصور من Apple. ويمكنك اختيار صور فردية دون منح وصول واسع إلى المكتبة.
No library permission needed§No library permission needed§Geen bibliotheektoestemming nodig§Aucune autorisation de photothèque nécessaire§Keine Mediathek-Berechtigung erforderlich§No se necesita permiso para la fototeca§Non è richiesta l’autorizzazione alla libreria§Não é necessária permissão para a fototeca§无需图库权限§ライブラリの許可は不要です§لا يلزم إذن للمكتبة
Free and complete§Free and complete§Gratis en compleet§Gratuit et complet§Kostenlos und vollständig§Gratis y completo§Gratuito e completo§Gratuito e completo§免费且功能完整§無料ですべて利用可能§مجاني ومتكامل
Every feature is open from the first launch. No subscription, no entry limit, no advertising and no account to create.§Every feature is open from the first launch. No subscription, no entry limit, no advertising and no account to create.§Elke functie is vanaf de eerste start beschikbaar. Geen abonnement, geen limiet op notities, geen reclame en geen account nodig.§Toutes les fonctions sont disponibles dès le premier lancement. Aucun abonnement, aucune limite d’entrées, aucune publicité et aucun compte à créer.§Alle Funktionen sind ab dem ersten Start verfügbar. Kein Abo, kein Eintragslimit, keine Werbung und kein Konto erforderlich.§Todas las funciones están disponibles desde el primer inicio. Sin suscripción, sin límite de entradas, sin publicidad y sin necesidad de crear una cuenta.§Ogni funzione è disponibile dal primo avvio. Nessun abbonamento, nessun limite di voci, nessuna pubblicità e nessun account da creare.§Todas as funcionalidades estão disponíveis desde a primeira utilização. Sem subscrição, sem limite de entradas, sem publicidade e sem necessidade de criar conta.§所有功能从首次启动起即可使用。无需订阅，没有条目限制、广告或注册账户。§すべての機能を初回起動時から利用できます。サブスクリプション、記録数の制限、広告、アカウント作成はありません。§جميع الميزات متاحة منذ التشغيل الأول. لا اشتراك، ولا حد للإدخالات، ولا إعلانات، ولا حاجة إلى إنشاء حساب.
iCloud sync§iCloud sync§iCloud-synchronisatie§Synchronisation iCloud§iCloud-Synchronisierung§Sincronización con iCloud§Sincronizzazione iCloud§Sincronização com iCloud§iCloud 同步§iCloud同期§مزامنة iCloud
What stays private§What stays private§Wat privé blijft§Ce qui reste privé§Was privat bleibt§Lo que permanece privado§Cosa resta privato§O que permanece privado§保持私密的内容§非公開のまま保たれるもの§ما يبقى خاصًا
Permissions§Permissions§Toestemmingen§Autorisations§Berechtigungen§Permisos§Autorizzazioni§Permissões§权限§アクセス許可§الأذونات
Built by JPH Systems.§Built by JPH Systems.§Gebouwd door JPH Systems.§Créé par JPH Systems.§Entwickelt von JPH Systems.§Creado por JPH Systems.§Creato da JPH Systems.§Criado pela JPH Systems.§由 JPH Systems 打造。§JPH Systemsが開発しました。§من تطوير JPH Systems.
Send bug reports and feature requests through the website.§Send bug reports and feature requests through the website.§Stuur foutmeldingen en functieverzoeken via de website.§Envoyez les rapports de bogues et les demandes de fonctions via le site web.§Sende Fehlerberichte und Funktionswünsche über die Website.§Envía informes de errores y solicitudes de funciones mediante el sitio web.§Invia segnalazioni di errori e richieste di funzioni tramite il sito web.§Envie relatórios de erros e pedidos de funcionalidades através do site.§请通过网站发送错误报告和功能请求。§不具合報告や機能リクエストはウェブサイトからお送りください。§أرسل تقارير الأخطاء وطلبات الميزات عبر الموقع الإلكتروني.
Saved on this device§Saved on this device§Op dit apparaat opgeslagen§Enregistré sur cet appareil§Auf diesem Gerät gespeichert§Guardado en este dispositivo§Salvato su questo dispositivo§Guardado neste dispositivo§已保存在此设备上§このデバイスに保存済み§محفوظ على هذا الجهاز
Could not save to this device.§Could not save to this device.§Opslaan op dit apparaat is mislukt.§Impossible d’enregistrer sur cet appareil.§Speichern auf diesem Gerät nicht möglich.§No se pudo guardar en este dispositivo.§Impossibile salvare su questo dispositivo.§Não foi possível guardar neste dispositivo.§无法保存到此设备。§このデバイスに保存できませんでした。§تعذّر الحفظ على هذا الجهاز.
No calendar is available to write to.§No calendar is available to write to.§Er is geen agenda beschikbaar om naar te schrijven.§Aucun calendrier n’est disponible pour l’écriture.§Kein Kalender zum Schreiben verfügbar.§No hay ningún calendario disponible para escribir.§Non è disponibile alcun calendario in cui scrivere.§Não está disponível nenhum calendário para escrita.§没有可写入的日历。§書き込み可能なカレンダーがありません。§لا يتوفر تقويم للكتابة إليه.
Calendar access is off. Turn it on in Settings.§Calendar access is off. Turn it on in Settings.§Agendatoegang is uitgeschakeld. Schakel deze in via Instellingen.§L’accès au calendrier est désactivé. Activez-le dans Réglages.§Der Kalenderzugriff ist deaktiviert. Aktiviere ihn in den Einstellungen.§El acceso al calendario está desactivado. Actívalo en Ajustes.§L’accesso al calendario è disattivato. Attivalo in Impostazioni.§O acesso ao calendário está desativado. Ative-o nas Definições.§日历访问已关闭。请在设置中将其打开。§カレンダーへのアクセスがオフです。設定でオンにしてください。§تم إيقاف الوصول إلى التقويم. فعّله في الإعدادات.
Reminders access is off. Turn it on in Settings.§Reminders access is off. Turn it on in Settings.§Toegang tot Herinneringen is uitgeschakeld. Schakel deze in via Instellingen.§L’accès aux rappels est désactivé. Activez-le dans Réglages.§Der Zugriff auf Erinnerungen ist deaktiviert. Aktiviere ihn in den Einstellungen.§El acceso a Recordatorios está desactivado. Actívalo en Ajustes.§L’accesso ai promemoria è disattivato. Attivalo in Impostazioni.§O acesso aos Lembretes está desativado. Ative-o nas Definições.§提醒事项访问已关闭。请在设置中将其打开。§リマインダーへのアクセスがオフです。設定でオンにしてください。§تم إيقاف الوصول إلى التذكيرات. فعّله في الإعدادات.
No reminders list is available.§No reminders list is available.§Er is geen herinneringenlijst beschikbaar.§Aucune liste de rappels n’est disponible.§Keine Erinnerungsliste verfügbar.§No hay ninguna lista de recordatorios disponible.§Non è disponibile alcun elenco di promemoria.§Não está disponível nenhuma lista de lembretes.§没有可用的提醒事项列表。§利用可能なリマインダーリストがありません。§لا تتوفر قائمة تذكيرات.
Reminder set for one hour from now.§Reminder set for one hour from now.§Herinnering ingesteld voor over één uur.§Rappel défini dans une heure.§Erinnerung für in einer Stunde eingestellt.§Recordatorio establecido para dentro de una hora.§Promemoria impostato tra un’ora.§Lembrete definido para daqui a uma hora.§提醒已设为一小时后。§1時間後にリマインダーを設定しました。§تم تعيين التذكير بعد ساعة من الآن.
Open journal§Open journal§Open Dagboek§Ouvrir Journal§Tagebuch öffnen§Abrir Diario§Apri Diario§Abrir Diário§打开日记§ジャーナルを開く§فتح اليوميات
format.version§Version %@ (%@)§Versie %@ (%@)§Version %@ (%@)§Version %@ (%@)§Versión %@ (%@)§Versione %@ (%@)§Versão %@ (%@)§版本 %@（%@）§バージョン %@（%@）§الإصدار %@ (%@)
format.journalVersion§Journal by JPH Systems, %@§Dagboek door JPH Systems, %@§Journal par JPH Systems, %@§Tagebuch von JPH Systems, %@§Diario de JPH Systems, %@§Diario di JPH Systems, %@§Diário da JPH Systems, %@§JPH Systems 的日记，%@§JPH Systemsのジャーナル、%@§اليوميات من JPH Systems، %@
format.synced§Synced %@§Synced %@§Synchronisé %@§Synchronisiert %@§Sincronizado %@§Sincronizzato %@§Sincronizado %@§已同步 %@§同期済み %@§تمت المزامنة %@
format.nextPrompt§Next prompt arrives at %@.§De volgende vraag komt om %@.§La prochaine question arrivera à %@.§Der nächste Impuls kommt um %@.§La próxima pregunta llegará a las %@.§Il prossimo spunto arriverà alle %@.§A próxima pergunta chega às %@.§下一个提示将在 %@ 到达。§次のお題は%@に届きます。§سيصل السؤال التالي في %@.
format.addedTo§Added to %@.§Toegevoegd aan %@.§Ajouté à %@.§Zu %@ hinzugefügt.§Añadido a %@.§Aggiunto a %@.§Adicionado a %@.§已添加到 %@。§%@に追加しました。§تمت الإضافة إلى %@.
format.entrySummary§%@ entries and %@ words written so far.§Tot nu toe %@ notities en %@ woorden geschreven.§%@ entrées et %@ mots écrits jusqu’à présent.§Bisher %@ Einträge und %@ Wörter geschrieben.§Hasta ahora, %@ entradas y %@ palabras escritas.§Finora %@ voci e %@ parole scritte.§Até agora, %@ entradas e %@ palavras escritas.§目前已写 %@ 个条目和 %@ 个字词。§これまでに%@件の記録と%@語を書きました。§تمت كتابة %@ من الإدخالات و%@ من الكلمات حتى الآن.
count.entry.one§%@ entry§%@ notitie§%@ entrée§%@ Eintrag§%@ entrada§%@ voce§%@ entrada§%@ 个条目§%@件の記録§إدخال واحد
count.entry.other§%@ entries§%@ notities§%@ entrées§%@ Einträge§%@ entradas§%@ voci§%@ entradas§%@ 个条目§%@件の記録§%@ إدخالات
count.word.one§%@ word§%@ woord§%@ mot§%@ Wort§%@ palabra§%@ parola§%@ palavra§%@ 个字词§%@語§كلمة واحدة
count.word.other§%@ words§%@ woorden§%@ mots§%@ Wörter§%@ palabras§%@ parole§%@ palavras§%@ 个字词§%@語§%@ كلمات
count.photo.one§%@ photo§%@ foto§%@ photo§%@ Foto§%@ foto§%@ foto§%@ fotografia§%@ 张照片§%@枚の写真§صورة واحدة
count.photo.other§%@ photos§%@ foto's§%@ photos§%@ Fotos§%@ fotos§%@ foto§%@ fotografias§%@ 张照片§%@枚の写真§%@ صور
accessibility.mood§Mood: %@§Stemming: %@§Humeur : %@§Stimmung: %@§Estado de ánimo: %@§Umore: %@§Humor: %@§心情：%@§気分：%@§الحالة المزاجية: %@
format.scheduleError§Could not schedule the prompt: %@§De vraag kon niet worden gepland: %@§Impossible de programmer la question : %@§Der Impuls konnte nicht geplant werden: %@§No se pudo programar la pregunta: %@§Impossibile programmare lo spunto: %@§Não foi possível agendar a pergunta: %@§无法安排提示：%@§お題をスケジュールできませんでした：%@§تعذّرت جدولة السؤال: %@
format.eventError§Could not save the event: %@§De afspraak kon niet worden opgeslagen: %@§Impossible d’enregistrer l’événement : %@§Das Ereignis konnte nicht gespeichert werden: %@§No se pudo guardar el evento: %@§Impossibile salvare l’evento: %@§Não foi possível guardar o evento: %@§无法保存日程：%@§イベントを保存できませんでした：%@§تعذّر حفظ الحدث: %@
format.reminderError§Could not save the reminder: %@§De herinnering kon niet worden opgeslagen: %@§Impossible d’enregistrer le rappel : %@§Die Erinnerung konnte nicht gespeichert werden: %@§No se pudo guardar el recordatorio: %@§Impossibile salvare il promemoria: %@§Não foi possível guardar o lembrete: %@§无法保存提醒事项：%@§リマインダーを保存できませんでした：%@§تعذّر حفظ التذكير: %@
format.recordingError§Could not start recording: %@§De opname kon niet worden gestart: %@§Impossible de démarrer l’enregistrement : %@§Die Aufnahme konnte nicht gestartet werden: %@§No se pudo iniciar la grabación: %@§Impossibile avviare la registrazione: %@§Não foi possível iniciar a gravação: %@§无法开始录音：%@§録音を開始できませんでした：%@§تعذّر بدء التسجيل: %@
format.calendarRequestError§Calendar access could not be requested: %@§Agendatoegang kon niet worden aangevraagd: %@§Impossible de demander l’accès au calendrier : %@§Der Kalenderzugriff konnte nicht angefragt werden: %@§No se pudo solicitar acceso al calendario: %@§Impossibile richiedere l’accesso al calendario: %@§Não foi possível pedir acesso ao calendário: %@§无法请求日历访问权限：%@§カレンダーへのアクセスを要求できませんでした：%@§تعذّر طلب الوصول إلى التقويم: %@
format.remindersRequestError§Reminders access could not be requested: %@§Toegang tot Herinneringen kon niet worden aangevraagd: %@§Impossible de demander l’accès aux rappels : %@§Der Zugriff auf Erinnerungen konnte nicht angefragt werden: %@§No se pudo solicitar acceso a Recordatorios: %@§Impossibile richiedere l’accesso ai promemoria: %@§Não foi possível pedir acesso aos Lembretes: %@§无法请求提醒事项访问权限：%@§リマインダーへのアクセスを要求できませんでした：%@§تعذّر طلب الوصول إلى التذكيرات: %@
"""
}

extension Bundle {
    @objc fileprivate func journalLocalizedString(
        forKey key: String,
        value: String?,
        table tableName: String?
    ) -> String {
        let localized = JournalLocalization.localized(key)
        if localized != key {
            return localized
        }

        return journalLocalizedString(
            forKey: key,
            value: value,
            table: tableName
        )
    }
}

@MainActor
func Text(_ value: String) -> SwiftUI.Text {
    SwiftUI.Text(verbatim: JournalLocalization.localized(value))
}

@MainActor
func Text<F>(
    _ input: F.FormatInput,
    format: F
) -> SwiftUI.Text where F: FormatStyle, F.FormatInput: Equatable, F.FormatOutput == String {
    SwiftUI.Text(input, format: format)
}

@MainActor
func Label(
    _ title: String,
    systemImage: String
) -> SwiftUI.Label<SwiftUI.Text, SwiftUI.Image> {
    SwiftUI.Label {
        SwiftUI.Text(verbatim: JournalLocalization.localized(title))
    } icon: {
        SwiftUI.Image(systemName: systemImage)
    }
}