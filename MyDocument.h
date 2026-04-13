//
//  MyDocument.h
//  LibraryVersion
//
//  Created by Qiu ShuYun on 2014-10-14.
//  Copyright © 2014 HYC. All rights reserved.
//

#import <Cocoa/Cocoa.h>
#include <stddef.h>
#include <string.h>
#include <malloc/malloc.h>
#include <crt_externs.h>
#include <Availability.h>
#include "mach-o/dyld.h"

#pragma mark - Type Definitions

/// Structure containing dynamic library version information
struct dylibInfo {
    char name[256];              ///< Library's path name
    char type[5];                ///< Library's architecture type (x86/x64)
    uint32_t timestamp;          ///< Library's build timestamp
    uint32_t current_version;    ///< Library's current version number
    uint32_t compatibility_version; ///< Library's compatibility version number
};

#pragma mark - MyDocument Interface

/// Main document class for displaying library version information
@interface MyDocument : NSDocument <NSTableViewDataSource, NSTableViewDelegate>

@property (weak) IBOutlet NSWindow *libraryVersionWindow;
@property (weak) IBOutlet NSButton *clearButton;
@property (weak) IBOutlet NSTableView *tableView;
@property (strong) NSMutableArray<NSData *> *versionInfoList;

/// Close all open dialogs
- (void)closeAllDialogs;

/// Clear all displayed version information
/// @param sender The object that triggered this action
- (IBAction)doClearAll:(id)sender;

/// Get version information for a 64-bit dynamic library
/// @param libraryPath Path to the dynamic library
/// @return Current version number or -1 if failed
- (int32_t)getDylibVersion64:(NSString *)libraryPath;

/// Get version information for a 32-bit dynamic library
/// @param libraryPath Path to the dynamic library
/// @return Current version number or -1 if failed
- (int32_t)getDylibVersion86:(NSString *)libraryPath;

@end
