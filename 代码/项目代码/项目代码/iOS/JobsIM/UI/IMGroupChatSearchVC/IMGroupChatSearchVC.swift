//
//  IMGroupChatSearchVC.swift
//  JobsIM
//
//  Created by Jobs on 2026年12月1日，星期二.
//

import UIKit
import SnapKit       // 自动布局约束
import JobsIMCore    // 即时通讯基础模型与协议
import JobsByUIKit   // UIKit 控件与配置封装
import JobsSwiftDSL  // 链式配置扩展

@MainActor
final class IMGroupChatSearchVC: IMBaseVC,
                                 UISearchBarDelegate,
                                 UITableViewDataSource,
                                 UITableViewDelegate {

    private struct Member {

        let id: String
        let name: String
        let aliases: [String]
    }

    private let conversationID: String
    private let namespace: IMNamespace
    private let family: String?
    private let people: [IMJSON]
    private let locate: (IMJSON) -> Void
    private var messages: [IMJSON] = []
    private var results: [IMJSON] = []
    private var mentionedMember: Member?
    private lazy var search = UISearchBar().byPlaceholder(IMStrings.text("search"))
        .byDelegate(self)
        .bySearchBarStyle(.minimal)
        .byAccessibilityIdentifier("group.search.field")
    private lazy var mentions = IMUI.button(IMStrings.text("groupSearchMentionedMember")) { [weak self] in
        self?.chooseMember()
    }.byAccessibilityIdentifier("group.search.mentions")
    private lazy var calendar = IMUI.button(IMStrings.text("groupSearchCalendar")) { [weak self] in
        self?.showCalendar()
    }.byAccessibilityIdentifier("group.search.calendar")
    private lazy var resultTable = UITableView.make(style: .plain)
        .byDelegate(self)
        .byDataSource(self)
        .byBackgroundColor(IMUI.background)
        .byAccessibilityIdentifier("group.search.results")
    private lazy var emptyResults = IMUI.label(IMStrings.text("empty"),
                                               style: .subheadline,
                                               color: IMUI.secondary)

    init(
        conversationID: String,
        members: [IMJSON],
        locate: @escaping (IMJSON) -> Void
    ) {
        self.conversationID = conversationID
        namespace = IMSession.shared.namespace
        family = IMSession.shared.currentCredentialPair?.familyID
        people = members
        self.locate = locate
        super.init(nibName: nil,
                   bundle: nil)
        hidesBottomBarWhenPushed = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    override func viewDidLoad() {
        screenTitle = IMStrings.text("groupSearchTitle")
        super.viewDidLoad()
        let shortcuts = UIStackView(arrangedSubviews: [mentions,
                                                       calendar]).bySpacing(8)
            .byDistribution(.fillEqually)
        let stack = IMUI.stack(spacing: 10).byAddArrangedSubviews([search,
                                                                   shortcuts,
                                                                   resultTable])
        stack.byAddTo(content) { make in
            make.edges.equalToSuperview().inset(12)
        }
        resultTable.keyboardDismissMode = .onDrag
        resultTable.rowHeight = UITableView.automaticDimension
        resultTable.estimatedRowHeight = 64
        resultTable.separatorColor = IMUI.separator
        emptyResults.textAlignment = .center
        refreshLocalMessages()
    }

    override func syncProjectionChanged() {
        refreshLocalMessages()
    }

    private var currentIdentity: Bool {
        session.namespace == namespace && session.currentCredentialPair?.familyID == family
    }

    private func refreshLocalMessages() {
        messages = loadLocalMessages()
        if !currentIdentity {
            mentionedMember = nil
        }
        refreshResults()
    }

    private func loadLocalMessages() -> [IMJSON] {
        guard currentIdentity else {
            return []
        }
        let cutoff = IMChatHistoryCutoff.load(conversationID,
                                              namespace: namespace)
        return session.cachedMessages(conversationID).filter { message in
            let status = message["status"].text
            return !message["id"].text.isEmpty
                && message["deleted"] != .bool(true)
                && message["contentUnavailable"] != .bool(true)
                && message["forwardUnavailable"] != .bool(true)
                && (status.isEmpty || session.demo && status == "demo")
                && cutoff.map {
                    IMChatHistoryCutoff.includes(message,
                                                 after: $0)
                } != false
        }
    }

    func searchBar(
        _ searchBar: UISearchBar,
        textDidChange searchText: String
    ) {
        refreshResults()
    }

    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        searchBar.resignFirstResponder()
    }

    private var keyword: String {
        (search.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func refreshResults() {
        let query = keyword
        if query.isEmpty && mentionedMember == nil {
            results = []
        } else {
            results = Array(messages.filter { message in
                let matchesMember = mentionedMember.map {
                    message["mentionedUserIds"].list.contains(.string($0.id))
                } ?? true
                return matchesMember && (query.isEmpty || IMChatPinBar.preview(message).localizedStandardContains(query))
            }.reversed())
        }
        resultTable.backgroundView = results.isEmpty && (!query.isEmpty || mentionedMember != nil) ? emptyResults : nil
        resultTable.reloadData()
    }

    private func chooseMember() {
        guard currentIdentity else {
            return
        }
        view.byEndEditing(true)
        let contacts = (try? session.store.list("contacts",
                                                namespace: namespace)) ?? []
        let ids = Set(messages.flatMap {
            $0["mentionedUserIds"].list.map(\.text)
        })
        let profiles = [session.user] + people + contacts
        let members = Dictionary(profiles.compactMap { profile -> (String, Member)? in
            let id = profile["id"].text
            let name = profile.firstText("displayName",
                                         "username")
            guard ids.contains(id),
                  !name.isEmpty else {
                return nil
            }
            let aliases = [profile["displayName"].text,
                           profile["username"].text].filter {
                               !$0.isEmpty
                           }
            return (id, Member(id: id,
                               name: name,
                               aliases: aliases))
        },
                                 uniquingKeysWith: { first, _ in
                                     first
                                 }).values
            .sorted {
                $0.name.localizedStandardCompare($1.name) == .orderedAscending
            }
        let picker = UIAlertController(title: IMStrings.text("groupSearchMentionedMember"),
                                       message: nil,
                                       preferredStyle: .alert)
        for member in members {
            picker.addAction(UIAlertAction(title: "@" + member.name,
                                           style: .default) { [weak self] _ in
                self?.applyMember(member)
            })
        }
        if members.isEmpty {
            picker.message = IMStrings.text("groupSearchNoMentions")
        }
        if mentionedMember != nil {
            picker.addAction(UIAlertAction(title: IMStrings.text("groupSearchClearMember"),
                                           style: .default) { [weak self] _ in
                self?.applyMember(nil)
            })
        }
        picker.addAction(UIAlertAction(title: IMStrings.text("cancel"),
                                       style: .cancel))
        present(picker,
                animated: true)
    }

    private func applyMember(_ member: Member?) {
        guard currentIdentity else {
            return
        }
        mentionedMember = member
        mentions.byTitle(member.map {
            "@" + $0.name
        } ?? IMStrings.text("groupSearchMentionedMember"))
        refreshResults()
    }

    private func showCalendar() {
        guard currentIdentity else {
            return
        }
        view.byEndEditing(true)
        let screen = IMGroupChatCalendarVC(loadMessages: { [weak self] in
            self?.loadLocalMessages() ?? []
        }) { [weak self] message in
            self?.locateIfAvailable(message)
        }
        byIMPush(screen)
    }

    private func locateIfAvailable(_ message: IMJSON) {
        refreshLocalMessages()
        guard currentIdentity,
              let current = messages.first(where: {
                  $0["id"] == message["id"]
              }) else {
            return
        }
        locate(current)
    }

    func tableView(
        _ tableView: UITableView,
        numberOfRowsInSection section: Int
    ) -> Int {
        return results.count
    }

    func tableView(
        _ tableView: UITableView,
        cellForRowAt indexPath: IndexPath
    ) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "result")
            ?? UITableViewCell(style: .default,
                               reuseIdentifier: "result")
        let message = results[indexPath.row]
        let text = IMChatPinBar.preview(message)
        let highlighted = NSMutableAttributedString(string: text)
        let document = text as NSString
        let terms = [keyword] + (mentionedMember?.aliases.map {
            "@" + $0
        } ?? [])
        for term in Set(terms) where !term.isEmpty {
            var remaining = NSRange(location: 0,
                                    length: document.length)
            while remaining.length > 0 {
                let match = document.range(of: term,
                                           options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive],
                                           range: remaining)
                guard match.location != NSNotFound else {
                    break
                }
                highlighted.addAttributes([.backgroundColor: IMGroupChatCalendarVC.highlight, .foregroundColor: UIColor.black],
                                          range: match)
                remaining = NSRange(location: NSMaxRange(match),
                                    length: document.length - NSMaxRange(match))
            }
        }
        var configuration = cell.defaultContentConfiguration()
        configuration.attributedText = highlighted
        configuration.textProperties.color = IMUI.foreground
        configuration.textProperties.numberOfLines = 3
        configuration.secondaryText = IMSyncProtocol.date(message["createdAt"].text)?
            .formatted(date: .abbreviated,
                       time: .shortened)
        configuration.secondaryTextProperties.color = IMUI.secondary
        cell.contentConfiguration = configuration
        cell.backgroundColor = IMUI.panel
        cell.accessibilityIdentifier = "group.search.result." + message["id"].text
        return cell
    }

    func tableView(
        _ tableView: UITableView,
        didSelectRowAt indexPath: IndexPath
    ) {
        tableView.deselectRow(at: indexPath,
                              animated: true)
        guard results.indices.contains(indexPath.row) else {
            return
        }
        locateIfAvailable(results[indexPath.row])
    }
}

@MainActor
private final class IMGroupChatCalendarVC: IMBaseVC {

    static let highlight = IMUI.calendarHighlight
    private var firstMessages: [Date: IMJSON] = [:]
    private let calendar: Calendar
    private let loadMessages: () -> [IMJSON]
    private let locate: (IMJSON) -> Void
    private var month = Date()
    private lazy var monthTitle = IMUI.label("",
                                             style: .headline)
    private lazy var days = IMUI.stack(spacing: 8)
    private lazy var previousMonth = monthButton("chevron.left",
                                                 key: "groupSearchPreviousMonth",
                                                 offset: -1)
    private lazy var nextMonth = monthButton("chevron.right",
                                             key: "groupSearchNextMonth",
                                             offset: 1)

    init(
        loadMessages: @escaping () -> [IMJSON],
        locate: @escaping (IMJSON) -> Void
    ) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: IMStrings.effectiveLanguage)
        calendar.timeZone = .current
        self.calendar = calendar
        self.loadMessages = loadMessages
        self.locate = locate
        super.init(nibName: nil,
                   bundle: nil)
        hidesBottomBarWhenPushed = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    override func viewDidLoad() {
        screenTitle = IMStrings.text("groupSearchCalendar")
        super.viewDidLoad()
        monthTitle.textAlignment = .center
        let controls = UIStackView(arrangedSubviews: [previousMonth,
                                                      monthTitle,
                                                      nextMonth])
        controls.alignment = .center
        let stack = IMUI.stack(spacing: 16).byAddArrangedSubviews([controls,
                                                                   days])
        stack.byAddTo(content) { make in
            make.top.leading.trailing.equalToSuperview().inset(16)
        }
        refreshCalendar(resetMonth: true)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        refreshCalendar()
    }

    override func syncProjectionChanged() {
        refreshCalendar()
    }

    private func refreshCalendar(resetMonth: Bool = false) {
        let dates = loadMessages().compactMap { message -> (Date, IMJSON)? in
            guard let date = IMSyncProtocol.date(message["createdAt"].text) else {
                return nil
            }
            return (date, message)
        }.sorted {
            $0.0 < $1.0
        }
        let updated = Dictionary(dates.map {
            (calendar.startOfDay(for: $0.0), $0.1)
        },
                                 uniquingKeysWith: { first, _ in
                                     first
                                 })
        guard resetMonth || firstMessages != updated else {
            return
        }
        firstMessages = updated
        let latest = dates.last?.0 ?? Date()
        if resetMonth || updated.isEmpty {
            month = calendar.dateInterval(of: .month,
                                          for: latest)?.start ?? latest
        }
        renderMonth()
    }

    private func monthButton(
        _ icon: String,
        key: String,
        offset: Int
    ) -> UIButton {
        let button = UIButton.sys().byImage(UIImage(systemName: icon))
            .byTintColor(IMUI.green)
            .byAccessibilityLabel(IMStrings.text(key))
            .onTap { [weak self] _ in
                guard let self,
                      let target = self.calendar.date(byAdding: .month,
                                                      value: offset,
                                                      to: self.month) else {
                    return
                }
                self.month = target
                self.renderMonth()
            }
        button.snp.makeConstraints { make in
            make.size.equalTo(44)
        }
        return button
    }

    private func renderMonth() {
        let locale = calendar.locale ?? .current
        monthTitle.byText(month.formatted(.dateTime.year().month(.wide).locale(locale)))
        let firstMonth = firstMessages.keys.min().flatMap {
            calendar.dateInterval(of: .month,
                                  for: $0)?.start
        }
        let lastMonth = firstMessages.keys.max().flatMap {
            calendar.dateInterval(of: .month,
                                  for: $0)?.start
        }
        previousMonth.isEnabled = firstMonth.map {
            month > $0
        } ?? false
        nextMonth.isEnabled = lastMonth.map {
            month < $0
        } ?? false
        days.arrangedSubviews.forEach {
            $0.removeFromSuperview()
        }
        let firstWeekday = calendar.firstWeekday - 1
        let names = calendar.veryShortStandaloneWeekdaySymbols
        days.byAddArrangedSubview(weekRow((0..<7).map { offset in
            let label = IMUI.label(names[(offset + firstWeekday) % 7],
                                   style: .caption1,
                                   color: IMUI.secondary)
            label.textAlignment = .center
            return label
        }))
        guard let range = calendar.range(of: .day,
                                         in: .month,
                                         for: month) else {
            return
        }
        let offset = (calendar.component(.weekday,
                                         from: month) - calendar.firstWeekday + 7) % 7
        let count = ((offset + range.count + 6) / 7) * 7
        for week in stride(from: 0,
                           to: count,
                           by: 7) {
            let cells = (week..<(week + 7)).map { index -> UIView in
                let day = index - offset + 1
                guard range.contains(day),
                      let date = calendar.date(byAdding: .day,
                                               value: day - 1,
                                               to: month) else {
                    return UIView()
                }
                return dayTile(day,
                               date: date)
            }
            days.byAddArrangedSubview(weekRow(cells))
        }
    }

    private func dayTile(
        _ day: Int,
        date: Date
    ) -> UIView {
        let tile = UIView()
        let dateKey = calendar.startOfDay(for: date)
        let message = firstMessages[dateKey]
        let button = UIButton.sys().byTitle(String(day))
            .byTitleColor(message == nil ? IMUI.secondary : .black)
            .byBackgroundColor(message == nil ? .clear : Self.highlight)
            .byCornerRadius(18)
            .byAccessibilityLabel(date.formatted(date: .complete,
                                                 time: .omitted))
            .onTap { [weak self] _ in
                if let message {
                    self?.locate(message)
                }
            }
        button.isEnabled = message != nil
        if message != nil {
            button.accessibilityIdentifier = "group.search.dayWithMessages"
        }
        button.byAddTo(tile) { make in
            make.center.equalToSuperview()
            make.size.equalTo(36)
        }
        return tile
    }

    private func weekRow(_ cells: [UIView]) -> UIStackView {
        let row = UIStackView(arrangedSubviews: cells).byDistribution(.fillEqually)
        row.snp.makeConstraints { make in
            make.height.equalTo(44)
        }
        return row
    }
}
