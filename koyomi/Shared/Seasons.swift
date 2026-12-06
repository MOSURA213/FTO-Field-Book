import Foundation

/// The 24 solar terms (sekki) and 72 microseasons (kō) of the traditional Japanese almanac.
/// Start dates are the usual modern ones; real dates drift by a day from year to year.
struct Sekki {
    let kanji: String, romaji: String, english: String
}

struct Ko: Identifiable {
    let id: Int           // 1...72
    let month: Int, day: Int
    let kanji: String, romaji: String, english: String
    var sekki: Sekki { Seasons.sekki[(id - 1) / 3] }
    var startLabel: String { "\(month)/\(day)" }
    var ordinal: Int { month * 100 + day }
}

enum Seasons {
    static let sekki: [Sekki] = [
        Sekki(kanji: "立春", romaji: "Risshun", english: "Beginning of spring"),
        Sekki(kanji: "雨水", romaji: "Usui", english: "Rainwater"),
        Sekki(kanji: "啓蟄", romaji: "Keichitsu", english: "Insects awaken"),
        Sekki(kanji: "春分", romaji: "Shunbun", english: "Spring equinox"),
        Sekki(kanji: "清明", romaji: "Seimei", english: "Pure and clear"),
        Sekki(kanji: "穀雨", romaji: "Kokuu", english: "Grain rains"),
        Sekki(kanji: "立夏", romaji: "Rikka", english: "Beginning of summer"),
        Sekki(kanji: "小満", romaji: "Shōman", english: "Lesser ripening"),
        Sekki(kanji: "芒種", romaji: "Bōshu", english: "Grain in ear"),
        Sekki(kanji: "夏至", romaji: "Geshi", english: "Summer solstice"),
        Sekki(kanji: "小暑", romaji: "Shōsho", english: "Lesser heat"),
        Sekki(kanji: "大暑", romaji: "Taisho", english: "Greater heat"),
        Sekki(kanji: "立秋", romaji: "Risshū", english: "Beginning of autumn"),
        Sekki(kanji: "処暑", romaji: "Shosho", english: "End of heat"),
        Sekki(kanji: "白露", romaji: "Hakuro", english: "White dew"),
        Sekki(kanji: "秋分", romaji: "Shūbun", english: "Autumn equinox"),
        Sekki(kanji: "寒露", romaji: "Kanro", english: "Cold dew"),
        Sekki(kanji: "霜降", romaji: "Sōkō", english: "Frost falls"),
        Sekki(kanji: "立冬", romaji: "Rittō", english: "Beginning of winter"),
        Sekki(kanji: "小雪", romaji: "Shōsetsu", english: "Lesser snow"),
        Sekki(kanji: "大雪", romaji: "Taisetsu", english: "Greater snow"),
        Sekki(kanji: "冬至", romaji: "Tōji", english: "Winter solstice"),
        Sekki(kanji: "小寒", romaji: "Shōkan", english: "Lesser cold"),
        Sekki(kanji: "大寒", romaji: "Daikan", english: "Greater cold"),
    ]

    static let ko: [Ko] = [
        Ko(id: 1, month: 2, day: 4, kanji: "東風解凍", romaji: "Harukaze kōri o toku", english: "East wind melts the ice"),
        Ko(id: 2, month: 2, day: 9, kanji: "黄鶯睍睆", romaji: "Kōō kenkan su", english: "Bush warblers sing in the mountains"),
        Ko(id: 3, month: 2, day: 14, kanji: "魚上氷", romaji: "Uo kōri o izuru", english: "Fish rise from the ice"),
        Ko(id: 4, month: 2, day: 19, kanji: "土脉潤起", romaji: "Tsuchi no shō uruoi okoru", english: "Rain moistens the soil"),
        Ko(id: 5, month: 2, day: 24, kanji: "霞始靆", romaji: "Kasumi hajimete tanabiku", english: "Mist starts to linger"),
        Ko(id: 6, month: 3, day: 1, kanji: "草木萌動", romaji: "Sōmoku mebae izuru", english: "Grass sprouts, trees bud"),
        Ko(id: 7, month: 3, day: 6, kanji: "蟄虫啓戸", romaji: "Sugomori mushito o hiraku", english: "Hibernating insects surface"),
        Ko(id: 8, month: 3, day: 11, kanji: "桃始笑", romaji: "Momo hajimete saku", english: "First peach blossoms"),
        Ko(id: 9, month: 3, day: 16, kanji: "菜虫化蝶", romaji: "Namushi chō to naru", english: "Caterpillars become butterflies"),
        Ko(id: 10, month: 3, day: 21, kanji: "雀始巣", romaji: "Suzume hajimete sukū", english: "Sparrows start to nest"),
        Ko(id: 11, month: 3, day: 26, kanji: "櫻始開", romaji: "Sakura hajimete saku", english: "First cherry blossoms"),
        Ko(id: 12, month: 3, day: 31, kanji: "雷乃発声", romaji: "Kaminari sunawachi koe o hassu", english: "Distant thunder"),
        Ko(id: 13, month: 4, day: 5, kanji: "玄鳥至", romaji: "Tsubame kitaru", english: "Swallows return"),
        Ko(id: 14, month: 4, day: 10, kanji: "鴻雁北", romaji: "Kōgan kaeru", english: "Wild geese fly north"),
        Ko(id: 15, month: 4, day: 15, kanji: "虹始見", romaji: "Niji hajimete arawaru", english: "First rainbows"),
        Ko(id: 16, month: 4, day: 20, kanji: "葭始生", romaji: "Ashi hajimete shōzu", english: "First reeds sprout"),
        Ko(id: 17, month: 4, day: 25, kanji: "霜止出苗", romaji: "Shimo yamite nae izuru", english: "Last frost, rice seedlings grow"),
        Ko(id: 18, month: 4, day: 30, kanji: "牡丹華", romaji: "Botan hana saku", english: "Peonies bloom"),
        Ko(id: 19, month: 5, day: 5, kanji: "蛙始鳴", romaji: "Kawazu hajimete naku", english: "Frogs start singing"),
        Ko(id: 20, month: 5, day: 10, kanji: "蚯蚓出", romaji: "Mimizu izuru", english: "Worms surface"),
        Ko(id: 21, month: 5, day: 15, kanji: "竹笋生", romaji: "Takenoko shōzu", english: "Bamboo shoots sprout"),
        Ko(id: 22, month: 5, day: 21, kanji: "蚕起食桑", romaji: "Kaiko okite kuwa o hamu", english: "Silkworms feast on mulberry leaves"),
        Ko(id: 23, month: 5, day: 26, kanji: "紅花栄", romaji: "Benibana sakau", english: "Safflowers bloom"),
        Ko(id: 24, month: 5, day: 31, kanji: "麦秋至", romaji: "Mugi no toki itaru", english: "Wheat ripens"),
        Ko(id: 25, month: 6, day: 6, kanji: "蟷螂生", romaji: "Kamakiri shōzu", english: "Praying mantises hatch"),
        Ko(id: 26, month: 6, day: 11, kanji: "腐草為螢", romaji: "Kusaretaru kusa hotaru to naru", english: "Rotten grass becomes fireflies"),
        Ko(id: 27, month: 6, day: 16, kanji: "梅子黄", romaji: "Ume no mi kibamu", english: "Plums turn yellow"),
        Ko(id: 28, month: 6, day: 21, kanji: "乃東枯", romaji: "Natsukarekusa karuru", english: "Self-heal withers"),
        Ko(id: 29, month: 6, day: 27, kanji: "菖蒲華", romaji: "Ayame hana saku", english: "Irises bloom"),
        Ko(id: 30, month: 7, day: 2, kanji: "半夏生", romaji: "Hange shōzu", english: "Crow-dipper sprouts"),
        Ko(id: 31, month: 7, day: 7, kanji: "温風至", romaji: "Atsukaze itaru", english: "Warm winds blow"),
        Ko(id: 32, month: 7, day: 12, kanji: "蓮始開", romaji: "Hasu hajimete hiraku", english: "First lotus blossoms"),
        Ko(id: 33, month: 7, day: 17, kanji: "鷹乃学習", romaji: "Taka sunawachi waza o narau", english: "Hawks learn to fly"),
        Ko(id: 34, month: 7, day: 23, kanji: "桐始結花", romaji: "Kiri hajimete hana o musubu", english: "Paulownia trees set seed"),
        Ko(id: 35, month: 7, day: 28, kanji: "土潤溽暑", romaji: "Tsuchi uruōte mushi atsushi", english: "Earth is damp, air is humid"),
        Ko(id: 36, month: 8, day: 2, kanji: "大雨時行", romaji: "Taiu tokidoki furu", english: "Great rains sometimes fall"),
        Ko(id: 37, month: 8, day: 7, kanji: "涼風至", romaji: "Suzukaze itaru", english: "Cool winds blow"),
        Ko(id: 38, month: 8, day: 12, kanji: "寒蝉鳴", romaji: "Higurashi naku", english: "Evening cicadas sing"),
        Ko(id: 39, month: 8, day: 17, kanji: "蒙霧升降", romaji: "Fukaki kiri matō", english: "Thick fog descends"),
        Ko(id: 40, month: 8, day: 23, kanji: "綿柎開", romaji: "Wata no hana shibe hiraku", english: "Cotton flowers bloom"),
        Ko(id: 41, month: 8, day: 28, kanji: "天地始粛", romaji: "Tenchi hajimete samushi", english: "The heat starts to die down"),
        Ko(id: 42, month: 9, day: 2, kanji: "禾乃登", romaji: "Kokumono sunawachi minoru", english: "Rice ripens"),
        Ko(id: 43, month: 9, day: 7, kanji: "草露白", romaji: "Kusa no tsuyu shiroshi", english: "Dew glistens white on grass"),
        Ko(id: 44, month: 9, day: 12, kanji: "鶺鴒鳴", romaji: "Sekirei naku", english: "Wagtails sing"),
        Ko(id: 45, month: 9, day: 17, kanji: "玄鳥去", romaji: "Tsubame saru", english: "Swallows leave"),
        Ko(id: 46, month: 9, day: 23, kanji: "雷乃収声", romaji: "Kaminari sunawachi koe o osamu", english: "Thunder ceases"),
        Ko(id: 47, month: 9, day: 28, kanji: "蟄虫坏戸", romaji: "Mushi kakurete to o fusagu", english: "Insects hole up underground"),
        Ko(id: 48, month: 10, day: 3, kanji: "水始涸", romaji: "Mizu hajimete karuru", english: "Farmers drain the fields"),
        Ko(id: 49, month: 10, day: 8, kanji: "鴻雁来", romaji: "Kōgan kitaru", english: "Wild geese return"),
        Ko(id: 50, month: 10, day: 13, kanji: "菊花開", romaji: "Kiku no hana hiraku", english: "Chrysanthemums bloom"),
        Ko(id: 51, month: 10, day: 18, kanji: "蟋蟀在戸", romaji: "Kirigirisu to ni ari", english: "Crickets chirp by the door"),
        Ko(id: 52, month: 10, day: 23, kanji: "霜始降", romaji: "Shimo hajimete furu", english: "First frost"),
        Ko(id: 53, month: 10, day: 28, kanji: "霎時施", romaji: "Kosame tokidoki furu", english: "Light rains sometimes fall"),
        Ko(id: 54, month: 11, day: 2, kanji: "楓蔦黄", romaji: "Momiji tsuta kibamu", english: "Maple leaves and ivy turn yellow"),
        Ko(id: 55, month: 11, day: 7, kanji: "山茶始開", romaji: "Tsubaki hajimete hiraku", english: "Camellias bloom"),
        Ko(id: 56, month: 11, day: 12, kanji: "地始凍", romaji: "Chi hajimete kōru", english: "The land starts to freeze"),
        Ko(id: 57, month: 11, day: 17, kanji: "金盞香", romaji: "Kinsenka saku", english: "Daffodils bloom"),
        Ko(id: 58, month: 11, day: 22, kanji: "虹蔵不見", romaji: "Niji kakurete miezu", english: "Rainbows hide"),
        Ko(id: 59, month: 11, day: 27, kanji: "朔風払葉", romaji: "Kitakaze konoha o harau", english: "North wind strips the leaves"),
        Ko(id: 60, month: 12, day: 2, kanji: "橘始黄", romaji: "Tachibana hajimete kibamu", english: "Tachibana citrus begins to yellow"),
        Ko(id: 61, month: 12, day: 7, kanji: "閉塞成冬", romaji: "Sora samuku fuyu to naru", english: "Cold skies, winter begins"),
        Ko(id: 62, month: 12, day: 12, kanji: "熊蟄穴", romaji: "Kuma ana ni komoru", english: "Bears start hibernating"),
        Ko(id: 63, month: 12, day: 17, kanji: "鱖魚群", romaji: "Sake no uo muragaru", english: "Salmon gather and swim upstream"),
        Ko(id: 64, month: 12, day: 22, kanji: "乃東生", romaji: "Natsukarekusa shōzu", english: "Self-heal sprouts"),
        Ko(id: 65, month: 12, day: 27, kanji: "麋角解", romaji: "Sawashika no tsuno otsuru", english: "Deer shed their antlers"),
        Ko(id: 66, month: 1, day: 1, kanji: "雪下出麦", romaji: "Yuki watarite mugi nobiru", english: "Wheat sprouts under the snow"),
        Ko(id: 67, month: 1, day: 5, kanji: "芹乃栄", romaji: "Seri sunawachi sakau", english: "Parsley flourishes"),
        Ko(id: 68, month: 1, day: 10, kanji: "水泉動", romaji: "Shimizu atataka o fukumu", english: "Springs thaw"),
        Ko(id: 69, month: 1, day: 15, kanji: "雉始雊", romaji: "Kiji hajimete naku", english: "Pheasants start to call"),
        Ko(id: 70, month: 1, day: 20, kanji: "款冬華", romaji: "Fuki no hana saku", english: "Butterburs bud"),
        Ko(id: 71, month: 1, day: 25, kanji: "水沢腹堅", romaji: "Sawamizu kōri tsumeru", english: "Ice thickens on the streams"),
        Ko(id: 72, month: 1, day: 30, kanji: "鶏始乳", romaji: "Niwatori hajimete toya ni tsuku", english: "Hens start laying eggs"),
    ]

    /// The microseason a date falls in.
    static func current(_ date: Date = .now, calendar: Calendar = .current) -> Ko {
        let c = calendar.dateComponents([.month, .day], from: date)
        let today = (c.month ?? 1) * 100 + (c.day ?? 1)
        let started = ko.filter { $0.month * 100 + $0.day <= today }
        return started.max { ($0.month * 100 + $0.day) < ($1.month * 100 + $1.day) } ?? ko[64]
    }

    static func next(after k: Ko) -> Ko { ko[k.id % 72] }

    /// Start date of a microseason in the year of the given date (or the following year if already past).
    static func startDate(of k: Ko, near date: Date = .now, calendar: Calendar = .current) -> Date {
        let year = calendar.component(.year, from: date)
        var comps = DateComponents(year: year, month: k.month, day: k.day)
        var d = calendar.date(from: comps) ?? date
        if d < calendar.startOfDay(for: date) {
            comps.year = year + 1
            d = calendar.date(from: comps) ?? d
        }
        return d
    }

    /// Days left in the current microseason, counting today.
    static func daysLeft(_ date: Date = .now, calendar: Calendar = .current) -> Int {
        let nextStart = startDate(of: next(after: current(date, calendar: calendar)), near: date, calendar: calendar)
        return max(1, calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: nextStart).day ?? 1)
    }

    static let weekdayKanji = ["日", "月", "火", "水", "木", "金", "土"]
}
