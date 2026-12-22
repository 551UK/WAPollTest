// WAPollTest for WhatsApp Messenger. Check runtime interfaces on every build.
// All delivery and poll construction use WhatsApp's existing native sender.
typedef void (*IMP)(void);
typedef void *MethodRef;
typedef void *IvarRef;
typedef _Bool Bool;
typedef void (^Audience)(Bool);
typedef void (*TextFn)(id,SEL,id,Bool,id,int,long,id,id,id,id,Bool,Bool,Bool,id,id);
extern Class objc_getClass(const char *);
extern SEL sel_registerName(const char *);
extern MethodRef class_getInstanceMethod(Class,SEL);
extern const char *method_getTypeEncoding(MethodRef);
extern IMP method_getImplementation(MethodRef);
extern SEL method_getName(MethodRef);
extern void *dlopen(const char *,int);
extern void *dlsym(void *,const char *);
typedef int (*LBMessage)(Class,SEL,void *,void *);
static LBMessage hookMessage;
typedef void (*SubstrateHook)(Class,SEL,IMP,IMP *);
static SubstrateHook substrateHook;
static int viaSubstrate(Class cls,SEL selector,void *replacement,void *previous){
    IMP prior=0;
    substrateHook(cls,selector,(IMP)replacement,&prior);
    if(!prior || prior==(IMP)replacement)return 1;
    *(IMP *)previous=prior;
    return 0;
}
extern IvarRef class_getInstanceVariable(Class,const char *);
extern const char *ivar_getTypeEncoding(IvarRef);
extern id object_getIvar(id,IvarRef);
extern Class objc_allocateClassPair(Class,const char *,unsigned long);
extern void objc_registerClassPair(Class);
extern Bool class_addMethod(Class,SEL,IMP,const char *);
extern int strcmp(const char *,const char *);
extern void NSLog(id,...);
extern char _dispatch_main_q;
extern void dispatch_after_f(unsigned long long,void *,void *,void(*)(void *));
extern unsigned long long dispatch_time(unsigned long long,long long);
@interface RuntimeAPI
+ (id)mainBundle;
+ (id)alloc;
+ (id)arrayWithObjects:(const id[])objects count:(unsigned long)count;
- (id)init;
- (void)release;
- (id)bundleIdentifier;
- (Bool)isEqualToString:(id)other;
- (Bool)isKindOfClass:(Class)c;
- (Bool)respondsToSelector:(SEL)s;
- (Bool)isIndividualChat;
- (Bool)isGroupChat;
- (Bool)isNewsletterChat;
- (Bool)hasAttachments;
- (id)quotedItem;
- (unsigned long)length;
- (unsigned long)lengthOfBytesUsingEncoding:(unsigned long)encoding;
- (id)stringByTrimmingCharactersInSet:(id)set;
+ (id)whitespaceAndNewlineCharacterSet;
- (id)initWithMessageSender:(id)sender accountProvider:(id)account
 messageAddOnToMessageAssociationStore:(id)store messagingService:(id)service
 signalManager:(id)manager stagePerfLogger:(id)logger utmStorageManager:(id)utm abProperties:(id)props;
- (void)sendPollCreationMessageWithName:(id)name options:(id)options
 selectableOptionsCount:(long)count chatSession:(id)chat mediaItemSender:(id)media
 attachments:(id)attachments fromViewController:(id)vc audienceSheetCompletion:(Audience)block;
@end
static TextFn original;
static Class pollClass,chatClass;
static IvarRef fields[7];
static id choices[2];
// Braille blank. Option names must remain distinct after trimming.
#define FIRST_OPTION @"\u2800"
#define SECOND_OPTION @"\u2800\u2800"
static id yes(id s,SEL c){return FIRST_OPTION;}
static id no(id s,SEL c){return SECOND_OPTION;}
static id empty(id s,SEL c){return (id)0;}
// The text-only option mapper in this version reads -text and uses nil fileHash.
static id option(const char *name,IMP title){
    Class c=objc_allocateClassPair(objc_getClass("NSObject"),name,0);
    if(!c || !class_addMethod(c,sel_registerName("text"),title,"@16@0:8") ||
       !class_addMethod(c,sel_registerName("mediaItem"),(IMP)empty,"@16@0:8")) return (id)0;
    objc_registerClassPair(c);
    return [[c alloc] init];
}
static MethodRef checked(Class c,SEL s,const char *signature){
    MethodRef m=class_getInstanceMethod(c,s);
    const char *types=m ? method_getTypeEncoding(m) : 0;
    return types && !strcmp(types,signature) ? m : 0;
}
enum { MaxPollBytes = 1024 };
static Bool eligible(int origin,Bool bulk,Bool special,Bool chat,Bool rich,unsigned long bytes){
    return origin==1 && !bulk && !special && chat && !rich && bytes>0 && bytes<=MaxPollBytes;
}
static Bool ordinary(id chat) {
    return [chat respondsToSelector:@selector(isNewsletterChat)] && ![chat isNewsletterChat] &&
      (([chat respondsToSelector:@selector(isIndividualChat)] && [chat isIndividualChat]) ||
       ([chat respondsToSelector:@selector(isGroupChat)] && [chat isGroupChat]));
}
static void sendText(id sender,SEL cmd,id text,Bool multi,id att,int origin,long entry,id chat,
 id status,id distribution,id creative,Bool fromURL,Bool opened,Bool autoSend,id vc,id done){
    if ([vc isKindOfClass:chatClass] && [text isKindOfClass:objc_getClass("NSString")] &&
        eligible(origin,multi,status||distribution||creative||fromURL||opened||autoSend,
          ordinary(chat),([att respondsToSelector:@selector(hasAttachments)] && [att hasAttachments]) ||
          ([att respondsToSelector:@selector(quotedItem)] && [att quotedItem]),
          [text lengthOfBytesUsingEncoding:4]) &&
        [[text stringByTrimmingCharactersInSet:[objc_getClass("NSCharacterSet") whitespaceAndNewlineCharacterSet]] length]) {
        id d[7];
        for(int i=0;i<7;i++) {
            d[i]=object_getIvar(sender,fields[i]);
            if(!d[i]) goto normal;
        }
        id options=[objc_getClass("NSArray") arrayWithObjects:choices count:2];
        id polls=[[pollClass alloc] initWithMessageSender:sender accountProvider:d[0]
            messageAddOnToMessageAssociationStore:d[1] messagingService:d[2] signalManager:d[3]
            stagePerfLogger:d[4] utmStorageManager:d[5] abProperties:d[6]];
        if (polls) {
            // A non-null audience callback is required even for a private chat.
            // The chat composer completion only stamps press timing on a text message.
            // It must not receive an audience callback value.
            [polls sendPollCreationMessageWithName:text options:options selectableOptionsCount:1
               chatSession:chat mediaItemSender:(id)0 attachments:(id)0 fromViewController:vc
               audienceSheetCompletion:^(Bool ignored){}];
            [polls release];
            return; // Never submit a second copy.
        }
    }
normal:
    original(sender,cmd,text,multi,att,origin,entry,chat,status,distribution,creative,fromURL,opened,autoSend,vc,done);
}
// Only the poll renderer gets a createSlices: override. No WAMessage is edited.
@interface LocalTextAPI
- (id)firstMessage;
- (Bool)isFromMe;
- (Bool)isOutgoingUserMessage;
+ (id)preferredFontForTextStyle:(id)style;
- (id)poll;
- (id)options;
- (id)name;
- (long)selectableOptionsCount;
- (unsigned long)count;
- (id)objectAtIndex:(unsigned long)idx;
- (id)userContext;
- (id)initWithUserContext:(id)ctx;
- (id)createSlices:(id)model;
- (id)messageAttributedText;
- (void)setMessageAttributedText:(id)text;
- (id)initWithString:(id)text attributes:(id)attrs;
+ (id)dictionaryWithObjects:(const id[])values forKeys:(const id[])keys count:(unsigned long)n;
+ (id)systemFontOfSize:(double)size;
+ (id)labelColor;
+ (id)blackColor;
+ (Bool)respondsToSelector:(SEL)selector;
- (id)retain;
@end
typedef id (*RenderFn)(id,SEL,id);
static RenderFn nativePoll;
static Class textSlicer,textSlice,modelClass;
static Bool matches(Bool own,long selectable,unsigned long count,Bool blankPair,Bool legacyPair,unsigned long bytes) {
    return own && selectable==1 && count==2 && (blankPair || legacyPair) && bytes>0 && bytes<=MaxPollBytes;
}
static id question(id model) {
    if (![model isKindOfClass:modelClass]) return (id)0;
    id msg=[model firstMessage];
    if (![msg respondsToSelector:@selector(poll)]) return (id)0;
    Bool own=[msg respondsToSelector:@selector(isFromMe)] ? [msg isFromMe] :
        ([msg respondsToSelector:@selector(isOutgoingUserMessage)] && [msg isOutgoingUserMessage]);
    if (!own) return (id)0;
    id p=[msg poll];
    if (![p isKindOfClass:objc_getClass("WAPoll")]) return (id)0;
    id options=[p options], title=[p name];
    if (![options isKindOfClass:objc_getClass("NSArray")] || [options count]!=2 ||
        ![title isKindOfClass:objc_getClass("NSString")]) return (id)0;
    id a=[options objectAtIndex:0],b=[options objectAtIndex:1];
    if (![a respondsToSelector:@selector(name)] || ![b respondsToSelector:@selector(name)]) return (id)0;
    id first=[a name], second=[b name];
    Bool blanks=[first isEqualToString:FIRST_OPTION] && [second isEqualToString:SECOND_OPTION];
    Bool thumbs=[first isEqualToString:@"👍"] && [second isEqualToString:@"👎"];
    return matches(own,[p selectableOptionsCount],2,blanks,thumbs,[title lengthOfBytesUsingEncoding:4])?title:(id)0;
}
static id tryTextLayout(id self,id model) {
    id body=question(model);
    if (!body) return (id)0;
    id ctx=[self userContext];
    if (!ctx) return (id)0;
    id font=[objc_getClass("UIFont") preferredFontForTextStyle:@"UICTFontTextStyleBody"];
    if (!font) font=[objc_getClass("UIFont") systemFontOfSize:17.0];
    Class colors=objc_getClass("UIColor");
    id color=[colors respondsToSelector:@selector(labelColor)] ? [colors labelColor] : [colors blackColor];
    if (!font || !color) return (id)0;
    id keys[]={@"NSFont",@"NSColor"},values[]={font,color};
    id attrs=[objc_getClass("NSDictionary") dictionaryWithObjects:values forKeys:keys count:2];
    id rich=[[objc_getClass("NSAttributedString") alloc] initWithString:body attributes:attrs];
    id layout=[[textSlicer alloc] initWithUserContext:ctx];
    id result=(id)0;
    @try {
        if (layout && rich) {
            id saved=[[model messageAttributedText] retain];
            id slices=(id)0;
            @try {
                [model setMessageAttributedText:rich];
                slices=[layout createSlices:model];
            } @finally {
                [model setMessageAttributedText:saved];
                [saved release];
            }
            if ([slices isKindOfClass:objc_getClass("NSArray")]) {
                for (unsigned long i=0;i<[slices count];i++) {
                    if ([[slices objectAtIndex:i] isKindOfClass:textSlice]) {result=slices;break;}
                }
            }
        }
    } @finally {
        [rich release]; [layout release];
    }
    return result;
}
static id render(id self,SEL cmd,id model) {
    id result=(id)0;
    @try { result=tryTextLayout(self,model); }
    @catch (id exception) { result=(id)0; }
    return result?result:nativePoll(self,cmd,model);
}
static void installDisplay(void){
    Class poll=objc_getClass("WAPollCreationMessageSlicer");
    textSlicer=objc_getClass("WATextMessageSlicer");
    textSlice=objc_getClass("WAMessageAttributedTextSlice");
    modelClass=objc_getClass("WAMessageContainerModel");
    if (!poll || !textSlicer || !textSlice || !modelClass) return;
    SEL make=@selector(createSlices:);
    MethodRef inherited=checked(poll,make,"@24@0:8@16");
    if (!inherited || !checked(textSlicer,make,"@24@0:8@16") ||
        !checked(modelClass,@selector(setMessageAttributedText:),"v24@0:8@16") ||
        !checked(modelClass,@selector(messageAttributedText),"@16@0:8") ||
        !checked(modelClass,@selector(firstMessage),"@16@0:8") ||
        !class_getInstanceMethod(poll,@selector(userContext)) ||
        !class_getInstanceMethod(textSlicer,@selector(initWithUserContext:))) return;
    nativePoll=(RenderFn)method_getImplementation(inherited);
    if (!nativePoll || nativePoll==render)return;
    if (hookMessage(poll,make,(void *)render,&nativePoll)!=0)return;
}

static void start(void *unused){
    @autoreleasepool {
        id b=[objc_getClass("NSBundle") mainBundle];
        if(![[b bundleIdentifier] isEqualToString:@"net.whatsapp.WhatsApp"])return;
        hookMessage=(LBMessage)dlsym((void *)-2,"LBHookMessage");
        if(!hookMessage){
            void *lib=dlopen("/usr/lib/libhooker.dylib",1);
            if(lib)hookMessage=(LBMessage)dlsym(lib,"LBHookMessage");
        }
        if(!hookMessage){
            substrateHook=(SubstrateHook)dlsym((void *)-2,"MSHookMessageEx");
            if(!substrateHook){
                void *lib=dlopen("/Library/Frameworks/CydiaSubstrate.framework/CydiaSubstrate",1);
                if(lib)substrateHook=(SubstrateHook)dlsym(lib,"MSHookMessageEx");
            }
            if(!substrateHook)return;
            hookMessage=viaSubstrate;
        }
        Class sender=objc_getClass("WAMessageSender");
        chatClass=objc_getClass("WAChatViewController");
        pollClass=objc_getClass("WAPollsMessageSender");
        if(!sender||!chatClass||!pollClass)return;
        MethodRef target=checked(sender,sel_registerName("sendMessageWithText:multicast:attachments:messageOrigin:creationEntryPoint:inChatSession:statusContentOriginInfo:statusDistributionInfo:statusCreativeToolsUsageInfo:hasTextFromURL:openedFromURL:smbAutomated:fromViewController:completion:"),"v108@0:8@16B24@28i36q40@48@56@64@72B80B84B88@92@?100");
        if(!target || !checked(pollClass,@selector(initWithMessageSender:accountProvider:messageAddOnToMessageAssociationStore:messagingService:signalManager:stagePerfLogger:utmStorageManager:abProperties:),"@80@0:8@16@24@32@40@48@56@64@72") ||
           !checked(pollClass,@selector(sendPollCreationMessageWithName:options:selectableOptionsCount:chatSession:mediaItemSender:attachments:fromViewController:audienceSheetCompletion:),"v80@0:8@16@24q32@40@48@56@64@?72"))return;
        const char *names[]={"_accountProvider","_messageAddOnToMessageAssociationStore","_messagingService","_signalManager","_stagePerfLogger","_utmStorageManager","_abProperties"};
        for(int i=0;i<7;i++){
            fields[i]=class_getInstanceVariable(sender,names[i]);
            const char *type=fields[i]?ivar_getTypeEncoding(fields[i]):0;
            if(!type || type[0]!='@' || type[1]=='?')return;
        }
        choices[0]=option("UK551AutoPollUp04",(IMP)yes);
        choices[1]=option("UK551AutoPollDown04",(IMP)no);
        if(!choices[0]||!choices[1])return;
        original=(TextFn)method_getImplementation(target);
        if(!original || original==sendText)return;
        if(hookMessage(sender,method_getName(target),(void *)sendText,&original)!=0)return;
        installDisplay();
    }
}
__attribute__((constructor))static void install(void){
    dispatch_after_f(dispatch_time(0,200000000LL),&_dispatch_main_q,0,start);
}
