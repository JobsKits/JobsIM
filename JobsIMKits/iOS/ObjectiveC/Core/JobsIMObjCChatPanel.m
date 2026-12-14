//
//  JobsIMObjCChatPanel.m
//  JobsIMKitsObjC
//
//  Created by Jobs on 2026年12月4日，星期五.
//

#import "JobsIMObjCChatPanel.h"

static NSString *JobsIMObjCDefaultText(JobsIMObjCChatLabel label) {
    BOOL chinese = [NSLocale.preferredLanguages.firstObject hasPrefix:@"zh"];
    switch (label) {
        case JobsIMObjCChatLabelRefresh:
            return chinese ? @"刷新" : @"Refresh";
        case JobsIMObjCChatLabelSend:
            return chinese ? @"发送" : @"Send";
        case JobsIMObjCChatLabelWriteMessage:
            return chinese ? @"输入消息" : @"Write a message";
        case JobsIMObjCChatLabelAddImage:
            return chinese ? @"添加图片" : @"Add image";
        case JobsIMObjCChatLabelImage:
            return chinese ? @"图片" : @"Image";
        case JobsIMObjCChatLabelLoading:
            return chinese ? @"正在加载消息" : @"Loading messages";
        case JobsIMObjCChatLabelEmpty:
            return chinese ? @"暂无消息" : @"No messages yet";
        case JobsIMObjCChatLabelLoadFailed:
            return chinese ? @"加载失败，请刷新" : @"Could not load messages. Refresh to try again.";
        case JobsIMObjCChatLabelSending:
            return chinese ? @"正在发送" : @"Sending";
        case JobsIMObjCChatLabelSendFailed:
            return chinese ? @"发送结果待核对，可以重试原消息" : @"Send unconfirmed. You can retry the original message.";
        case JobsIMObjCChatLabelRetry:
            return chinese ? @"重试原消息" : @"Retry original message";
        case JobsIMObjCChatLabelClosed:
            return chinese ? @"会话已关闭" : @"Conversation closed";
        case JobsIMObjCChatLabelImageFailed:
            return chinese ? @"无法选择图片" : @"Could not select an image";
        case JobsIMObjCChatLabelUnknownSender:
            return chinese ? @"群成员" : @"Group member";
    }
    return @"";
}

@interface JobsIMObjCChatPanel () <UITableViewDataSource, UITextFieldDelegate>
@property(nonatomic, strong) JobsIMObjCConversation *conversation;
@property(nonatomic, strong, nullable) id<JobsIMObjCChatTransport> transport;
@property(nonatomic, copy, nullable) JobsIMObjCChatText customText;
@property(nonatomic, strong) NSMutableArray<JobsIMObjCMessage *> *messages;
@property(nonatomic, strong, nullable) NSObject *operation;
@property(nonatomic, strong, nullable) NSObject *historyOperation;
@property(nonatomic, strong) NSMutableArray<JobsIMObjCMessage *> *acceptedDuringRefresh;
@property(nonatomic, copy, nullable) NSString *pendingClientID;
@property(nonatomic, copy, nullable) NSString *pendingText;
@property(nonatomic, copy, nullable) NSData *pendingImage;
@property(nonatomic, strong, nullable) NSNumber *status;

@property(nonatomic) BOOL mounted;
@property(nonatomic, strong) UILabel *heading;
@property(nonatomic, strong) UILabel *statusLabel;
@property(nonatomic, strong) UITableView *table;
@property(nonatomic, strong) UITextField *input;
@property(nonatomic, strong) UIButton *refreshButton;
@property(nonatomic, strong) UIButton *sendButton;
@property(nonatomic, strong) UIButton *retryButton;
@property(nonatomic, strong) UIButton *imageButton;
@property(nonatomic, strong) UIStackView *top;
@property(nonatomic, strong) UIStackView *composer;
@property(nonatomic, strong) UIStackView *content;
@end

@implementation JobsIMObjCChatPanel

+ (instancetype)directChatWithConversation:(JobsIMObjCConversation *)conversation
                                 transport:(id<JobsIMObjCChatTransport>)transport
                                      text:(JobsIMObjCChatText)text {
    return [self panelWithConversation:conversation kind:JobsIMObjCConversationKindDirect transport:transport text:text];
}

+ (instancetype)chatRoomWithConversation:(JobsIMObjCConversation *)conversation
                               transport:(id<JobsIMObjCChatTransport>)transport
                                    text:(JobsIMObjCChatText)text {
    return [self panelWithConversation:conversation kind:JobsIMObjCConversationKindGroup transport:transport text:text];
}

+ (instancetype)panelWithConversation:(JobsIMObjCConversation *)conversation
                                 kind:(JobsIMObjCConversationKind)kind
                            transport:(id<JobsIMObjCChatTransport>)transport
                                 text:(JobsIMObjCChatText)text {
    if (conversation.kind != kind || [self trimmed:conversation.identifier].length == 0 || [self trimmed:conversation.currentUserID].length == 0 || !transport) {
        return nil;
    }
    return [[self alloc] initWithConversation:conversation transport:transport text:text];
}

- (instancetype)initWithConversation:(JobsIMObjCConversation *)conversation
                          transport:(id<JobsIMObjCChatTransport>)transport
                               text:(JobsIMObjCChatText)text {
    self = [super initWithNibName:nil bundle:nil];
    if (self) {
        _conversation = conversation;
        _transport = transport;
        _customText = [text copy];
        _messages = NSMutableArray.array;
        _acceptedDuringRefresh = NSMutableArray.array;
        self.title = conversation.title;
    }
    return self;
}

+ (NSString *)trimmed:(NSString *)text {
    return [text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.systemBackgroundColor;
    self.view.directionalLayoutMargins = NSDirectionalEdgeInsetsMake(8, 12, 8, 12);
    _heading = [[UILabel alloc] init];
    _heading.text = self.transport ? self.conversation.title : nil;
    _heading.font = [UIFont preferredFontForTextStyle:UIFontTextStyleHeadline];
    _heading.adjustsFontForContentSizeCategory = YES;
    _heading.numberOfLines = 0;
    _heading.accessibilityTraits |= UIAccessibilityTraitHeader;
    _statusLabel = [[UILabel alloc] init];
    _statusLabel.textColor = UIColor.secondaryLabelColor;
    _statusLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    _statusLabel.adjustsFontForContentSizeCategory = YES;
    _statusLabel.numberOfLines = 0;
    _statusLabel.accessibilityIdentifier = @"JobsIMKits.status";
    _table = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    _table.dataSource = self;
    _table.allowsSelection = NO;
    _table.keyboardDismissMode = UIScrollViewKeyboardDismissModeInteractive;
    _table.rowHeight = UITableViewAutomaticDimension;
    _table.accessibilityIdentifier = @"JobsIMKits.messages";
    _input = [[UITextField alloc] init];
    _input.borderStyle = UITextBorderStyleRoundedRect;
    _input.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    _input.adjustsFontForContentSizeCategory = YES;
    _input.placeholder = [self localized:JobsIMObjCChatLabelWriteMessage];
    _input.returnKeyType = UIReturnKeySend;
    _input.accessibilityIdentifier = @"JobsIMKits.text";
    _input.delegate = self;
    [_input addTarget:self action:@selector(inputChanged) forControlEvents:UIControlEventEditingChanged];
    _refreshButton = [self button:JobsIMObjCChatLabelRefresh action:@selector(refresh) identifier:@"refresh"];
    _sendButton = [self button:JobsIMObjCChatLabelSend action:@selector(sendInput) identifier:@"send"];
    _retryButton = [self button:JobsIMObjCChatLabelRetry action:@selector(retry) identifier:@"retry"];
    _imageButton = [self button:JobsIMObjCChatLabelAddImage action:@selector(selectImage) identifier:@"addImage"];
    _top = [[UIStackView alloc] initWithArrangedSubviews:@[_heading, _refreshButton]];
    _top.alignment = UIStackViewAlignmentCenter;
    _top.spacing = 8;
    _composer = [[UIStackView alloc] initWithArrangedSubviews:@[_imageButton, _input, _sendButton]];
    _composer.alignment = UIStackViewAlignmentCenter;
    _composer.spacing = 8;
    _content = [[UIStackView alloc] initWithArrangedSubviews:@[_top, _table, _statusLabel, _retryButton, _composer]];
    _content.axis = UILayoutConstraintAxisVertical;
    _content.spacing = 6;
    _content.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:_content];
    UILayoutGuide *margins = self.view.layoutMarginsGuide;
    NSLayoutConstraint *keyboard = [_content.bottomAnchor constraintEqualToAnchor:self.view.keyboardLayoutGuide.topAnchor constant:-8];
    keyboard.priority = UILayoutPriorityDefaultHigh;
    [NSLayoutConstraint activateConstraints:@[
        [_content.topAnchor constraintEqualToAnchor:margins.topAnchor],
        [_content.leadingAnchor constraintEqualToAnchor:margins.leadingAnchor],
        [_content.trailingAnchor constraintEqualToAnchor:margins.trailingAnchor],
        [_content.bottomAnchor constraintLessThanOrEqualToAnchor:margins.bottomAnchor],
        keyboard,
        [_input.heightAnchor constraintGreaterThanOrEqualToConstant:44],
        [_table.heightAnchor constraintGreaterThanOrEqualToConstant:1]
    ]];
    [self render:NO];
    [self refresh];
}

- (void)didMoveToParentViewController:(UIViewController *)parent {
    [super didMoveToParentViewController:parent];
    if (parent) {
        self.mounted = YES;
    } else if (self.mounted) {
        [self invalidate];
    }
}

- (void)viewDidDisappear:(BOOL)animated {
    [super viewDidDisappear:animated];
    if (self.isBeingDismissed || self.navigationController.isBeingDismissed) {
        [self invalidate];
    }
}

- (void)invalidate {
    self.operation = nil;
    self.historyOperation = nil;
    [self.acceptedDuringRefresh removeAllObjects];
    self.transport = nil;
    [self.messages removeAllObjects];
    [self clearPending];
    self.status = @(JobsIMObjCChatLabelClosed);
    self.title = nil;
    self.heading.text = nil;
    self.input.text = nil;
    if (self.isViewLoaded) {
        [self.view endEditing:YES];
        [self render:YES];
    }
}

- (void)refresh {
    id<JobsIMObjCChatTransport> transport = self.transport;
    if (!transport || self.historyOperation) {
        return;
    }
    NSObject *operation = [[NSObject alloc] init];
    self.historyOperation = operation;
    self.status = @(self.pendingClientID ? (self.operation ? JobsIMObjCChatLabelSending : JobsIMObjCChatLabelSendFailed)
                                         : JobsIMObjCChatLabelLoading);
    [self render:NO];
    __weak typeof(self) weakPanel = self;
    NSString *identifier = self.conversation.identifier;
    [transport loadMessagesForConversation:identifier completion:^(NSArray<JobsIMObjCMessage *> *messages, NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            typeof(self) panel = weakPanel;
            if (!panel || panel.historyOperation != operation) {
                return;
            }
            panel.historyOperation = nil;
            if (!error && messages) {
                NSMutableSet<NSString *> *ids = NSMutableSet.set;
                [panel.messages removeAllObjects];
                NSArray<JobsIMObjCMessage *> *combined = [messages arrayByAddingObjectsFromArray:panel.acceptedDuringRefresh];
                for (JobsIMObjCMessage *message in combined) {
                    if ([message.conversationID isEqualToString:identifier] && message.identifier.length && ![ids containsObject:message.identifier]) {
                        [ids addObject:message.identifier];
                        [panel.messages addObject:message];
                    }
                }
                if (panel.pendingClientID) {
                    for (JobsIMObjCMessage *message in panel.messages) {
                        if ([panel isAccepted:message clientID:panel.pendingClientID]) {
                            [panel clearPending];
                            panel.operation = nil;
                            break;
                        }
                    }
                }
                panel.status = panel.messages.count ? nil : @(JobsIMObjCChatLabelEmpty);
            } else {
                panel.status = @(JobsIMObjCChatLabelLoadFailed);
            }
            [panel.acceptedDuringRefresh removeAllObjects];
            if (panel.pendingClientID) {
                panel.status = @(panel.operation ? JobsIMObjCChatLabelSending : JobsIMObjCChatLabelSendFailed);
            }
            [panel render:YES];
        });
    }];
}

- (BOOL)isAccepted:(JobsIMObjCMessage *)message clientID:(NSString *)clientID {
    return message.identifier.length && [message.conversationID isEqualToString:self.conversation.identifier] &&
        [message.senderID isEqualToString:self.conversation.currentUserID] && [message.clientMessageID isEqualToString:clientID];
}

- (void)sendText:(NSString *)text {
    NSString *body = [self.class trimmed:text];
    if (!body.length || !self.transport || self.operation || self.historyOperation || self.pendingClientID) {
        return;
    }
    self.pendingClientID = NSUUID.UUID.UUIDString.lowercaseString;
    self.pendingText = body;
    if ([[self.class trimmed:self.input.text] isEqualToString:body]) {
        self.input.text = @"";
    }
    [self transmit];
}

- (void)retry {
    if (!self.historyOperation) {
        [self transmit];
    }
}

- (void)transmit {
    id<JobsIMObjCChatTransport> transport = self.transport;
    NSString *clientID = self.pendingClientID;
    if (!transport || !clientID || self.operation) {
        return;
    }
    NSObject *operation = [[NSObject alloc] init];
    self.operation = operation;
    self.status = @(JobsIMObjCChatLabelSending);
    [self render:YES];
    NSString *identifier = self.conversation.identifier;
    __weak typeof(self) weakPanel = self;
    JobsIMObjCChatSendResult complete = ^(JobsIMObjCMessage *message, NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            typeof(self) panel = weakPanel;
            if (!panel || panel.operation != operation) {
                return;
            }
            if (error || ![panel isAccepted:message clientID:clientID]) {
                panel.status = @(JobsIMObjCChatLabelSendFailed);
                [panel finish];
                return;
            }
            NSUInteger index = [panel.messages indexOfObjectPassingTest:^BOOL(JobsIMObjCMessage *old,
                                                                             __unused NSUInteger position,
                                                                             __unused BOOL *stop) {
                return [old.identifier isEqualToString:message.identifier];
            }];
            if (index == NSNotFound) {
                [panel.messages addObject:message];
            } else {
                panel.messages[index] = message;
            }
            if (panel.historyOperation) {
                [panel.acceptedDuringRefresh addObject:message];
            }
            [panel clearPending];
            panel.status = nil;
            [panel finish];
            if (panel.isViewLoaded) {
                [panel.table scrollToRowAtIndexPath:[NSIndexPath indexPathForRow:panel.messages.count - 1 inSection:0]
                                 atScrollPosition:UITableViewScrollPositionBottom animated:NO];
            }
        });
    };
    if (self.pendingImage && [transport conformsToProtocol:@protocol(JobsIMObjCMediaTransport)]) {
        [(id<JobsIMObjCMediaTransport>)transport sendImage:self.pendingImage conversationID:identifier clientMessageID:clientID completion:complete];
    } else if (self.pendingText) {
        [transport sendText:self.pendingText conversationID:identifier clientMessageID:clientID completion:complete];
    } else {
        self.status = @(JobsIMObjCChatLabelSendFailed);
        [self finish];
    }
}

- (void)selectImage {
    id<JobsIMObjCChatTransport> transport = self.transport;
    if (![transport conformsToProtocol:@protocol(JobsIMObjCMediaTransport)] || self.operation || self.historyOperation || self.pendingClientID) {
        return;
    }
    NSObject *operation = [[NSObject alloc] init];
    self.operation = operation;
    [self render:NO];
    __weak typeof(self) weakPanel = self;
    [(id<JobsIMObjCMediaTransport>)transport pickImageFromPresenter:self completion:^(NSData *data, NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            typeof(self) panel = weakPanel;
            if (!panel || panel.operation != operation) {
                return;
            }
            if (error) {
                panel.status = @(JobsIMObjCChatLabelImageFailed);
            }
            [panel finish];
            if (!error && data.length) {
                panel.pendingClientID = NSUUID.UUID.UUIDString.lowercaseString;
                panel.pendingImage = data;
                [panel transmit];
            }
        });
    }];
}

- (void)clearPending {
    self.pendingClientID = nil;
    self.pendingText = nil;
    self.pendingImage = nil;
}

- (void)finish {
    self.operation = nil;
    [self render:YES];
}

- (void)render:(BOOL)reload {
    if (!self.isViewLoaded) {
        return;
    }
    BOOL available = self.transport && !self.operation && !self.historyOperation;
    self.refreshButton.enabled = self.transport && !self.historyOperation;
    self.input.enabled = available && !self.pendingClientID;
    self.sendButton.enabled = self.input.enabled && [self.class trimmed:self.input.text].length;
    self.retryButton.hidden = !available || !self.pendingClientID;
    self.composer.hidden = !self.transport;
    self.imageButton.hidden = ![self.transport conformsToProtocol:@protocol(JobsIMObjCMediaTransport)];
    self.imageButton.enabled = self.input.enabled;
    self.statusLabel.text = self.status ? [self localized:self.status.integerValue] : nil;
    self.statusLabel.hidden = !self.status;
    if (reload) {
        [self.table reloadData];
    }
}

- (NSString *)localized:(JobsIMObjCChatLabel)label {
    return (self.customText ? self.customText(label) : nil) ?: JobsIMObjCDefaultText(label);
}

- (UIButton *)button:(JobsIMObjCChatLabel)label action:(SEL)action identifier:(NSString *)identifier {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    [button setTitle:[self localized:label] forState:UIControlStateNormal];
    button.titleLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleCallout];
    button.titleLabel.adjustsFontForContentSizeCategory = YES;
    button.titleLabel.numberOfLines = 0;
    [button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    button.accessibilityIdentifier = [@"JobsIMKits." stringByAppendingString:identifier];
    [button.heightAnchor constraintGreaterThanOrEqualToConstant:44].active = YES;
    return button;
}

- (void)inputChanged {
    [self render:NO];
}

- (void)sendInput {
    [self sendText:self.input.text];
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    [self sendInput];
    return YES;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return self.messages.count + (self.pendingClientID ? 1 : 0);
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    NSString *reuse = @"JobsIMKitsMessage";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:reuse];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:reuse];
    }
    UIListContentConfiguration *configuration = [UIListContentConfiguration subtitleCellConfiguration];
    configuration.textProperties.numberOfLines = 0;
    configuration.secondaryTextProperties.numberOfLines = 0;
    configuration.imageProperties.maximumSize = CGSizeMake(64, 64);
    NSUInteger row = (NSUInteger)indexPath.row;
    if (row < self.messages.count) {
        JobsIMObjCMessage *message = self.messages[row];
        configuration.text = !message.text.length && message.imageData ? [self localized:JobsIMObjCChatLabelImage] : message.text;
        if (message.imageData) {
            configuration.image = [UIImage imageWithData:message.imageData];
        }
        if (self.conversation.kind == JobsIMObjCConversationKindGroup) {
            configuration.secondaryText = message.senderName.length ? message.senderName : [self localized:JobsIMObjCChatLabelUnknownSender];
        }
    } else {
        configuration.text = self.pendingText ?: [self localized:JobsIMObjCChatLabelImage];
        JobsIMObjCChatLabel label = self.status.integerValue == JobsIMObjCChatLabelSending
            ? JobsIMObjCChatLabelSending : JobsIMObjCChatLabelSendFailed;
        configuration.secondaryText = [self localized:label];
    }
    cell.contentConfiguration = configuration;
    return cell;
}
@end
