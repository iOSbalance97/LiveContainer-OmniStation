//
//  XPCClient.m
//  AltStore
//
//  Created by s s on 2025/7/20.
//  Copyright © 2025 SideStore. All rights reserved.
//
#include "XPCServer.h"
#include "../LiveContainer/utils.h"
#include "../LiveContainer/LCSharedUtils.h"
@import UIKit;

// LuxStore: motor escrito en Swift dentro de nuestro SideStore
@interface NSObject(LuxStoreEngineSwift)
+ (void)handleRequest:(NSString*)requestJSON
               prompt:(void (^)(NSString* question, void (^answer)(NSString* replyJSON)))prompt
           completion:(void (^)(NSString* responseJSON))completion;
@end

@interface SideStoreClient(Swift)
- (void)performRefreshForRealWithIdentifier:(NSString*)identifier
                            mangledTypeName:(NSString*)mangledTypeName
                                     server:(id <RefreshServer> _Nonnull)server;

@end

static LiveProcessSideStoreHandler* handler = nil;
void installSideStoreHooks(void);

@implementation SideStoreClient

+ (SideStoreClient*)shared {
    static SideStoreClient* sharedClient = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        sharedClient = [SideStoreClient new];
    });

    return sharedClient;
}

+ (void)load {
    if(!NSUserDefaults.isSideStore) return;
    
    installSideStoreHooks();
    
    if(!NSUserDefaults.isLiveProcess) return;
    
    handler = [PrivClass(LiveProcessSideStoreHandler) shared];
    installSideStoreNotificationHooks();
    handler.connection.exportedInterface = [NSXPCInterface interfaceWithProtocol:@protocol(RefreshClient)];
    handler.connection.exportedObject = SideStoreClient.shared;

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(appDidFinishLaunching:)
                                                 name:UIApplicationDidFinishLaunchingNotification
                                               object:nil];
}

// Implement the callback method
+ (void)appDidFinishLaunching:(NSNotification *)notification {
    NSDictionary *launchOptions = notification.userInfo;
    [handler.server finishedLaunching];
}

- (void) relaunchLC {
    [LCSharedUtils launchToGuestAppWithClassicMode:0];
}

- (void)refreshAllAppsWithIdentifier:(NSString*)identifier mangledTypeName:(NSString *)mangledTypeName {
    if(!handler) {
        return;
    }
    [self performRefreshForRealWithIdentifier:identifier mangledTypeName:mangledTypeName server:handler.server];
}

// LuxStore: reenvía la petición al motor que vive en nuestro SideStore (LuxStoreEngine.swift)
- (void)luxStoreRequest:(NSString*)requestJSON reply:(void (^)(NSString* responseJSON))reply {
    Class engine = NSClassFromString(@"LuxStoreEngine");
    if(!handler || !engine || ![engine respondsToSelector:@selector(handleRequest:prompt:completion:)]) {
        reply(@"{\"ok\":false,\"error\":\"El motor de LuxStore no está disponible en esta SideStore\"}");
        return;
    }
    NSObject<RefreshServer>* server = handler.server;
    [(id)engine handleRequest:requestJSON
                       prompt:^(NSString* question, void (^answer)(NSString*)) {
        [server luxStorePrompt:question reply:^(NSString* replyJSON) {
            answer(replyJSON ?: @"{}");
        }];
    }
                   completion:^(NSString* responseJSON) {
        reply(responseJSON ?: @"{}");
    }];
}

@end
