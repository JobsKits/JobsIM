//
//  IMDialingRegion.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月26日，星期六.
//

import Foundation

/// 同一区号的首项用于国际号码回填。手动选择过同号地区时保留用户的选择。
struct IMDialingRegion: Identifiable,
                        Hashable,
                        Sendable {
    let id: String
    let digits: String
    private let english: String
    private let chinese: String

    var flag: String {
        let scalars = id.unicodeScalars.compactMap { value in
            return UnicodeScalar(127397 + value.value)
        }
        return String(String.UnicodeScalarView(scalars))
    }

    var prefix: String {
        return "+" + digits
    }

    var caption: String {
        return flag + " " + prefix
    }

    func name(in locale: Locale) -> String {
        if let name = locale.localizedString(forRegionCode: id),
           !name.isEmpty, name != id {
            return name
        }
        return locale.identifier.hasPrefix("zh") ? chinese : english
    }

    static func initial(region: String? = Locale.current.region?.identifier) -> Self {
        let preferred = region?.uppercased()
        return all.first { $0.id == preferred } ?? china
    }

    static func matching(
        _ query: String,
        locale: Locale
    ) -> [Self] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if term.isEmpty {
            return all
        }
        let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive, .widthInsensitive]
        return all.filter { item in
            let combined = [item.id, item.prefix, item.name(in: locale), item.english, item.chinese, item.flag]
                .joined(separator: " ")
            return combined.range(of: term,
                                  options: options,
                                  locale: locale) != nil
        }
    }

    private static func compact(_ source: String) -> String? {
        var result = ""
        for character in source {
            if character.isWhitespace || "().-".contains(character) {
                continue
            }
            if character == "+" || character == "＋" {
                guard result.isEmpty else {
                    return nil
                }
                result.append("+")
                continue
            }
            guard character.isNumber, let digit = character.wholeNumberValue,
                  (0...9).contains(digit) else {
                return nil
            }
            result.append(String(digit))
        }
        return result.hasPrefix("00") ? "+" + result.dropFirst(2) : result
    }

    func internationalNumber(_ input: String) -> String? {
        guard let value = Self.compact(input), !value.isEmpty else {
            return nil
        }
        let full = value.hasPrefix("+") ? value : prefix + value
        guard (8...16).contains(full.count), !full.hasPrefix("+0") else {
            return nil
        }
        return full
    }

    func split(_ input: String) -> (region: Self, national: String)? {
        guard let compact = Self.compact(input), compact.hasPrefix("+"),
              (8...16).contains(compact.count) else {
            return nil
        }
        let chosen: Self?
        if compact.hasPrefix(prefix) {
            chosen = self
        } else {
            chosen = Self.all.first { compact.hasPrefix($0.prefix) }
        }
        guard let chosen else {
            return nil
        }
        return (chosen, String(compact.dropFirst(chosen.prefix.count)))
    }

    private static let china = Self(id: "CN",
                                    digits: "86",
                                    english: "China",
                                    chinese: "中国")

    static let all: [Self] = table.split(separator: "\n").compactMap { row in
        let fields = row.split(separator: "\t")
        guard fields.count == 4 else {
            return nil
        }
        return Self(id: String(fields[0]),
                    digits: String(fields[1]),
                    english: String(fields[2]),
                    chinese: String(fields[3]))
    }

    // ISO 3166-1、国际区号、英语名、简中名。顺序与其他客户端共用的区号清单一致。
    private static let table = """
    US	1	United States	美国
    AG	1	Antigua & Barbuda	安提瓜和巴布达
    AI	1	Anguilla	安圭拉
    AS	1	American Samoa	美属萨摩亚
    BB	1	Barbados	巴巴多斯
    BM	1	Bermuda	百慕大
    BS	1	Bahamas	巴哈马
    CA	1	Canada	加拿大
    DM	1	Dominica	多米尼克
    DO	1	Dominican Republic	多米尼加共和国
    GD	1	Grenada	格林纳达
    GU	1	Guam	关岛
    JM	1	Jamaica	牙买加
    KN	1	St. Kitts & Nevis	圣基茨和尼维斯
    KY	1	Cayman Islands	开曼群岛
    LC	1	St. Lucia	圣卢西亚
    MP	1	Northern Mariana Islands	北马里亚纳群岛
    MS	1	Montserrat	蒙特塞拉特
    PR	1	Puerto Rico	波多黎各
    SX	1	Sint Maarten	荷属圣马丁
    TC	1	Turks & Caicos Islands	特克斯和凯科斯群岛
    TT	1	Trinidad & Tobago	特立尼达和多巴哥
    VC	1	St. Vincent & Grenadines	圣文森特和格林纳丁斯
    VG	1	British Virgin Islands	英属维尔京群岛
    VI	1	U.S. Virgin Islands	美属维尔京群岛
    RU	7	Russia	俄罗斯
    KZ	7	Kazakhstan	哈萨克斯坦
    EG	20	Egypt	埃及
    ZA	27	South Africa	南非
    GR	30	Greece	希腊
    NL	31	Netherlands	荷兰
    BE	32	Belgium	比利时
    FR	33	France	法国
    ES	34	Spain	西班牙
    HU	36	Hungary	匈牙利
    IT	39	Italy	意大利
    VA	39	Vatican City	梵蒂冈
    RO	40	Romania	罗马尼亚
    CH	41	Switzerland	瑞士
    AT	43	Austria	奥地利
    GB	44	United Kingdom	英国
    GG	44	Guernsey	根西岛
    IM	44	Isle of Man	马恩岛
    JE	44	Jersey	泽西岛
    DK	45	Denmark	丹麦
    SE	46	Sweden	瑞典
    NO	47	Norway	挪威
    SJ	47	Svalbard & Jan Mayen	斯瓦尔巴和扬马延
    PL	48	Poland	波兰
    DE	49	Germany	德国
    PE	51	Peru	秘鲁
    MX	52	Mexico	墨西哥
    CU	53	Cuba	古巴
    AR	54	Argentina	阿根廷
    BR	55	Brazil	巴西
    CL	56	Chile	智利
    CO	57	Colombia	哥伦比亚
    VE	58	Venezuela	委内瑞拉
    MY	60	Malaysia	马来西亚
    AU	61	Australia	澳大利亚
    CC	61	Cocos (Keeling) Islands	科科斯（基林）群岛
    CX	61	Christmas Island	圣诞岛
    ID	62	Indonesia	印度尼西亚
    PH	63	Philippines	菲律宾
    NZ	64	New Zealand	新西兰
    SG	65	Singapore	新加坡
    TH	66	Thailand	泰国
    JP	81	Japan	日本
    KR	82	South Korea	韩国
    VN	84	Vietnam	越南
    CN	86	China	中国
    TR	90	Türkiye	土耳其
    IN	91	India	印度
    PK	92	Pakistan	巴基斯坦
    AF	93	Afghanistan	阿富汗
    LK	94	Sri Lanka	斯里兰卡
    MM	95	Myanmar (Burma)	缅甸
    IR	98	Iran	伊朗
    SS	211	South Sudan	南苏丹
    MA	212	Morocco	摩洛哥
    EH	212	Western Sahara	西撒哈拉
    DZ	213	Algeria	阿尔及利亚
    TN	216	Tunisia	突尼斯
    LY	218	Libya	利比亚
    GM	220	Gambia	冈比亚
    SN	221	Senegal	塞内加尔
    MR	222	Mauritania	毛里塔尼亚
    ML	223	Mali	马里
    GN	224	Guinea	几内亚
    CI	225	Côte d’Ivoire	科特迪瓦
    BF	226	Burkina Faso	布基纳法索
    NE	227	Niger	尼日尔
    TG	228	Togo	多哥
    BJ	229	Benin	贝宁
    MU	230	Mauritius	毛里求斯
    LR	231	Liberia	利比里亚
    SL	232	Sierra Leone	塞拉利昂
    GH	233	Ghana	加纳
    NG	234	Nigeria	尼日利亚
    TD	235	Chad	乍得
    CF	236	Central African Republic	中非共和国
    CM	237	Cameroon	喀麦隆
    CV	238	Cape Verde	佛得角
    ST	239	São Tomé & Príncipe	圣多美和普林西比
    GQ	240	Equatorial Guinea	赤道几内亚
    GA	241	Gabon	加蓬
    CG	242	Congo - Brazzaville	刚果（布）
    CD	243	Congo - Kinshasa	刚果（金）
    AO	244	Angola	安哥拉
    GW	245	Guinea-Bissau	几内亚比绍
    IO	246	British Indian Ocean Territory	英属印度洋领地
    AC	247	Ascension Island	阿森松岛
    SC	248	Seychelles	塞舌尔
    SD	249	Sudan	苏丹
    RW	250	Rwanda	卢旺达
    ET	251	Ethiopia	埃塞俄比亚
    SO	252	Somalia	索马里
    DJ	253	Djibouti	吉布提
    KE	254	Kenya	肯尼亚
    TZ	255	Tanzania	坦桑尼亚
    UG	256	Uganda	乌干达
    BI	257	Burundi	布隆迪
    MZ	258	Mozambique	莫桑比克
    ZM	260	Zambia	赞比亚
    MG	261	Madagascar	马达加斯加
    RE	262	Réunion	留尼汪
    YT	262	Mayotte	马约特
    ZW	263	Zimbabwe	津巴布韦
    NA	264	Namibia	纳米比亚
    MW	265	Malawi	马拉维
    LS	266	Lesotho	莱索托
    BW	267	Botswana	博茨瓦纳
    SZ	268	Eswatini	斯威士兰
    KM	269	Comoros	科摩罗
    SH	290	St. Helena, Ascension & Tristan da Cunha	圣赫勒拿
    TA	290	Tristan da Cunha	特里斯坦-达库尼亚群岛
    ER	291	Eritrea	厄立特里亚
    AW	297	Aruba	阿鲁巴
    FO	298	Faroe Islands	法罗群岛
    GL	299	Greenland	格陵兰
    GI	350	Gibraltar	直布罗陀
    PT	351	Portugal	葡萄牙
    LU	352	Luxembourg	卢森堡
    IE	353	Ireland	爱尔兰
    IS	354	Iceland	冰岛
    AL	355	Albania	阿尔巴尼亚
    MT	356	Malta	马耳他
    CY	357	Cyprus	塞浦路斯
    FI	358	Finland	芬兰
    AX	358	Åland Islands	奥兰群岛
    BG	359	Bulgaria	保加利亚
    LT	370	Lithuania	立陶宛
    LV	371	Latvia	拉脱维亚
    EE	372	Estonia	爱沙尼亚
    MD	373	Moldova	摩尔多瓦
    AM	374	Armenia	亚美尼亚
    BY	375	Belarus	白俄罗斯
    AD	376	Andorra	安道尔
    MC	377	Monaco	摩纳哥
    SM	378	San Marino	圣马力诺
    UA	380	Ukraine	乌克兰
    RS	381	Serbia	塞尔维亚
    ME	382	Montenegro	黑山
    XK	383	Kosovo	科索沃
    HR	385	Croatia	克罗地亚
    SI	386	Slovenia	斯洛文尼亚
    BA	387	Bosnia & Herzegovina	波斯尼亚和黑塞哥维那
    MK	389	North Macedonia	北马其顿
    CZ	420	Czechia	捷克
    SK	421	Slovakia	斯洛伐克
    LI	423	Liechtenstein	列支敦士登
    FK	500	Falkland Islands	福克兰群岛
    BZ	501	Belize	伯利兹
    GT	502	Guatemala	危地马拉
    SV	503	El Salvador	萨尔瓦多
    HN	504	Honduras	洪都拉斯
    NI	505	Nicaragua	尼加拉瓜
    CR	506	Costa Rica	哥斯达黎加
    PA	507	Panama	巴拿马
    PM	508	St. Pierre & Miquelon	圣皮埃尔和密克隆群岛
    HT	509	Haiti	海地
    GP	590	Guadeloupe	瓜德罗普
    BL	590	St. Barthélemy	圣巴泰勒米
    MF	590	St. Martin	法属圣马丁
    BO	591	Bolivia	玻利维亚
    GY	592	Guyana	圭亚那
    EC	593	Ecuador	厄瓜多尔
    GF	594	French Guiana	法属圭亚那
    PY	595	Paraguay	巴拉圭
    MQ	596	Martinique	马提尼克
    SR	597	Suriname	苏里南
    UY	598	Uruguay	乌拉圭
    CW	599	Curaçao	库拉索
    BQ	599	Caribbean Netherlands	荷属加勒比区
    TL	670	Timor-Leste	东帝汶
    NF	672	Norfolk Island	诺福克岛
    BN	673	Brunei	文莱
    NR	674	Nauru	瑙鲁
    PG	675	Papua New Guinea	巴布亚新几内亚
    TO	676	Tonga	汤加
    SB	677	Solomon Islands	所罗门群岛
    VU	678	Vanuatu	瓦努阿图
    FJ	679	Fiji	斐济
    PW	680	Palau	帕劳
    WF	681	Wallis & Futuna	瓦利斯和富图纳
    CK	682	Cook Islands	库克群岛
    NU	683	Niue	纽埃
    WS	685	Samoa	萨摩亚
    KI	686	Kiribati	基里巴斯
    NC	687	New Caledonia	新喀里多尼亚
    TV	688	Tuvalu	图瓦卢
    PF	689	French Polynesia	法属波利尼西亚
    TK	690	Tokelau	托克劳
    FM	691	Micronesia	密克罗尼西亚
    MH	692	Marshall Islands	马绍尔群岛
    KP	850	North Korea	朝鲜
    HK	852	Hong Kong SAR China	中国香港特别行政区
    MO	853	Macao SAR China	中国澳门特别行政区
    KH	855	Cambodia	柬埔寨
    LA	856	Laos	老挝
    BD	880	Bangladesh	孟加拉国
    TW	886	Taiwan	台湾
    MV	960	Maldives	马尔代夫
    LB	961	Lebanon	黎巴嫩
    JO	962	Jordan	约旦
    SY	963	Syria	叙利亚
    IQ	964	Iraq	伊拉克
    KW	965	Kuwait	科威特
    SA	966	Saudi Arabia	沙特阿拉伯
    YE	967	Yemen	也门
    OM	968	Oman	阿曼
    PS	970	Palestinian Territories	巴勒斯坦领土
    AE	971	United Arab Emirates	阿拉伯联合酋长国
    IL	972	Israel	以色列
    BH	973	Bahrain	巴林
    QA	974	Qatar	卡塔尔
    BT	975	Bhutan	不丹
    MN	976	Mongolia	蒙古
    NP	977	Nepal	尼泊尔
    TJ	992	Tajikistan	塔吉克斯坦
    TM	993	Turkmenistan	土库曼斯坦
    AZ	994	Azerbaijan	阿塞拜疆
    GE	995	Georgia	格鲁吉亚
    KG	996	Kyrgyzstan	吉尔吉斯斯坦
    UZ	998	Uzbekistan	乌兹别克斯坦
    """
}
