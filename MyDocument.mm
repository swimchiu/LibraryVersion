//
//  MyDocument.mm
//  LibraryVersion
//
//  Created by Qiu ShuYun on 2014-10-14.
//  Copyright © 2014 HYC. All rights reserved.
//

#import <dlfcn.h>
#import "MyDocument.h"

#pragma mark - Private Interface

@interface MyDocument ()

@property (nonatomic) dylib currentDylib;

@end

#pragma mark - Implementation

@implementation MyDocument

#pragma mark - Lifecycle

- (instancetype)init
{
    self = [super init];
    if (self) {
        _versionInfoList = [[NSMutableArray alloc] init];
    }
    return self;
}

- (void)dealloc
{
    // Release interface
}

- (void)awakeFromNib
{
    [[NSNotificationCenter defaultCenter]
         addObserver:self 
            selector:@selector(closeWindow:)
                name:NSWindowWillCloseNotification 
              object:self.libraryVersionWindow];
    
    [[NSNotificationCenter defaultCenter]
         addObserver:self 
            selector:@selector(terminate:)
                name:NSApplicationWillTerminateNotification 
              object:nil];
    
    [self.tableView setDataSource:self];
    [self.tableView setDelegate:self];
    [self.tableView setTarget:self];
    
    [self.tableView registerForDraggedTypes:[NSArray arrayWithObjects:NSFilenamesPboardType, nil]];
    [self.tableView setDraggingSourceOperationMask:NSDragOperationCopy forLocal:NO];
    [self.libraryVersionWindow setTitle:@"Library Version"];
}

#pragma mark - Window Management

- (void)closeWindow:(NSNotification *)notification
{
    [[NSNotificationCenter defaultCenter] removeObserver:self name:nil object:nil];
    [NSApp terminate:nil];
}

- (NSString *)windowNibName
{
    return @"MyDocument";
}

- (void)windowControllerDidLoadNib:(NSWindowController *)windowController
{
    [super windowControllerDidLoadNib:windowController];
}

- (NSData *)dataRepresentationOfType:(NSString *)fileType
{
    return nil;
}

- (BOOL)loadDataRepresentation:(NSData *)data ofType:(NSString *)fileType
{
    return YES;
}

- (NSString *)displayName
{
    NSString *documentTitle = @"Library Version";
    
    NSArray *windowControllers = [self windowControllers];
    
    if ([windowControllers count] > 0) {
        NSWindowController *controller = [windowControllers objectAtIndex:0];
        NSWindow *window = [controller window];
        documentTitle = [window title];
    }
    
    return documentTitle;
}

#pragma mark - Application Events

- (void)terminate:(NSNotification *)notification
{
    // Handle termination
}

- (void)closeAllDialogs
{
    if ([self.libraryVersionWindow isVisible]) {
        [self.libraryVersionWindow close];
    }
}

#pragma mark - Table View Data Source

- (NSInteger)numberOfRowsInTableView:(NSTableView *)tableView
{
    return [self.versionInfoList count];
}

- (id)tableView:(NSTableView *)tableView
       objectValueForTableColumn:(NSTableColumn *)tableColumn
                             row:(NSInteger)rowIndex
{
    NSString *identifier = [tableColumn identifier];
    
    const struct dylibInfo *info = (const struct dylibInfo *)[[self.versionInfoList objectAtIndex:rowIndex] bytes];
    
    if ([identifier isEqualToString:@"File Name"]) {
        return [NSString stringWithFormat:@"%s", info->name];
    }
    else if ([identifier isEqualToString:@"Library Type"]) {
        return [NSString stringWithFormat:@"%s", info->type];
    }
    else if ([identifier isEqualToString:@"Current Version"]) {
        if (info->current_version != 0) {
            return [NSString stringWithFormat:@"%d.%d.%d", 
                    (0xFF0000 & info->current_version) >> 16,
                    (0x00FF00 & info->current_version) >> 8,
                    0x0000FF & info->current_version];
        }
    }
    else if ([identifier isEqualToString:@"Compatibility Version"]) {
        if (info->compatibility_version != 0) {
            return [NSString stringWithFormat:@"%d.%d.%d", 
                    (0xFF0000 & info->compatibility_version) >> 16,
                    (0x00FF00 & info->compatibility_version) >> 8,
                    0x0000FF & info->compatibility_version];
        }
    }
    else if ([identifier isEqualToString:@"Build Time"]) {
        if (info->timestamp != 0) {
            return [NSString stringWithFormat:@"%d", info->timestamp];
        }
    }
    
    return nil;
}

#pragma mark - Dynamic Library Version Extraction

- (int32_t)getDylibVersion64:(NSString *)libraryPath
{
    const char *libraryName = [libraryPath UTF8String];
    void *dylibHandle = dlopen(libraryName, RTLD_LOCAL);
    
    unsigned long i, j, n;
    struct load_command *loadCommands, *lc;
    struct dylib_command *dl;
    const struct mach_header *mh;
    
    n = _dyld_image_count();
    for (i = 0; i < n; i++) {
        mh = _dyld_get_image_header(i);
        if (mh->filetype != MH_DYLIB) {
            continue;
        }
        
#if __LP64__
        loadCommands = (struct load_command *)((char *)mh + sizeof(struct mach_header_64));
#else
        loadCommands = (struct load_command *)((char *)mh + sizeof(struct mach_header));
#endif
        
        lc = loadCommands;
        for (j = 0; j < mh->ncmds; j++) {
            if (lc->cmd == LC_ID_DYLIB) {
                dl = (struct dylib_command *)lc;
                if (strcmp(_dyld_get_image_name(i), libraryName) == 0) {
                    self.currentDylib = dl->dylib;
                    printf("x64 dynamic library\n");
                    printf("current_version:%d\n", self.currentDylib.current_version);
                    printf("compatibility_version:%d\n", self.currentDylib.compatibility_version);
                    printf("timestamp:%d\n", self.currentDylib.timestamp);
                    
                    if (dylibHandle) {
                        dlclose(dylibHandle);
                    }
                    
                    return dl->dylib.current_version;
                }
            }
            lc = (struct load_command *)((char *)lc + lc->cmdsize);
        }
    }
    
    if (dylibHandle) {
        dlclose(dylibHandle);
    }
    
    return -1;
}

- (int32_t)getDylibVersion86:(NSString *)libraryPath
{
    const char *filePath = [libraryPath UTF8String];
    FILE *fileHandle = fopen(filePath, "r");
    
    if (!fileHandle) {
        return -1;
    }
    
    struct mach_header mh;
    size_t bytesRead = fread(&mh, 1, sizeof(mh), fileHandle);
    
    if (bytesRead != sizeof(mh)) {
        fclose(fileHandle);
        return -1;
    }
    
    if (mh.filetype != MH_DYLIB) {
        fclose(fileHandle);
        return -1;
    }
    
    int32_t result = -1;
    
    for (int j = 0; j < mh.ncmds; j++) {
        struct load_command loadCommand;
        fread(&loadCommand, 1, sizeof(loadCommand), fileHandle);
        
        switch (loadCommand.cmd) {
            case LC_SEGMENT:
            case LC_UUID:
            case LC_DYLD_INFO_ONLY:
            case LC_SYMTAB:
            case LC_LOAD_DYLIB:
                break;
                
            case LC_ID_DYLIB:
            {
                fseek(fileHandle, -sizeof(load_command), SEEK_CUR);
                struct dylib_command dl = {0};
                fread(&dl, 1, sizeof(dylib_command), fileHandle);
                self.currentDylib = dl.dylib;
                printf("x86 dynamic library\n");
                printf("current_version:%d\n", self.currentDylib.current_version);
                printf("compatibility_version:%d\n", self.currentDylib.compatibility_version);
                printf("timestamp:%d\n", self.currentDylib.timestamp);
                result = 0;
                break;
            }
                
            default:
                break;
        }
        
        fseek(fileHandle, loadCommand.cmdsize - sizeof(loadCommand), SEEK_CUR);
        
        if (result == 0) {
            break;
        }
    }
    
    fclose(fileHandle);
    return (result == 0) ? self.currentDylib.current_version : -1;
}

#pragma mark - Actions

- (IBAction)doClearAll:(id)sender
{
    [self.versionInfoList removeAllObjects];
    [self.tableView reloadData];
}

#pragma mark - Table View Drag and Drop

- (BOOL)tableView:(NSTableView *)tableView 
    writeRowsWithIndexes:(NSIndexSet *)rowIndexes 
          toPasteboard:(NSPasteboard *)pasteboard
{
    if (tableView != self.tableView) {
        return NO;
    }
    
    NSUInteger firstIndex = [rowIndexes firstIndex];
    if (firstIndex == NSNotFound) {
        return NO;
    }
    
    NSMutableArray *dragFileList = [[NSMutableArray alloc] init];
    NSUInteger currentIndex = firstIndex;
    
    while (currentIndex != NSNotFound) {
        const struct dylibInfo *info = (const struct dylibInfo *)[self.versionInfoList objectAtIndex:currentIndex].bytes;
        NSString *filePath = [NSString stringWithFormat:@"%s", info->name];
        [dragFileList addObject:filePath];
        currentIndex = [rowIndexes indexGreaterThanIndex:currentIndex];
    }
    
    NSArray *fileList = [NSArray arrayWithArray:dragFileList];
    [dragFileList release];
    
    [pasteboard declareTypes:[NSArray arrayWithObject:NSFilenamesPboardType] owner:nil];
    [pasteboard setPropertyList:fileList forType:NSFilenamesPboardType];
    
    return YES;
}

- (NSDragOperation)tableView:(NSTableView *)tableView 
              validateDrop:(id <NSDraggingInfo>)info 
             proposedRow:(NSInteger)row 
    proposedDropOperation:(NSTableViewDropOperation)dropOperation
{
    if (tableView != self.tableView) {
        return NSDragOperationNone;
    }
    
    NSPasteboard *pasteboard = [info draggingPasteboard];
    NSArray *pasteTypes = [NSArray arrayWithObjects:NSFilenamesPboardType, nil];
    NSString *bestType = [pasteboard availableTypeFromArray:pasteTypes];
    
    if (bestType != nil) {
        NSArray *files = [pasteboard propertyListForType:NSFilenamesPboardType];
        
        for (NSString *fileName in files) {
            if ([[fileName pathExtension] isEqualToString:@"dylib"]) {
                return NSDragOperationEvery;
            }
        }
    }
    
    return NSDragOperationNone;
}

- (BOOL)tableView:(NSTableView *)tableView 
           acceptDrop:(id <NSDraggingInfo>)info 
                row:(NSInteger)row 
       dropOperation:(NSTableViewDropOperation)dropOperation
{
    if (tableView != self.tableView) {
        return NO;
    }
    
    NSPasteBoard *pasteboard = [info draggingPasteboard];
    NSArray *pasteTypes = [NSArray arrayWithObjects:NSFilenamesPboardType, nil];
    NSString *bestType = [pasteboard availableTypeFromArray:pasteTypes];
    
    if (bestType == nil) {
        return NO;
    }
    
    NSArray *files = [pasteboard propertyListForType:NSFilenamesPboardType];
    NSMutableArray *validFiles = [[NSMutableArray alloc] init];
    
    for (NSString *fileName in files) {
        if (![[fileName pathExtension] isEqualToString:@"dylib"]) {
            continue;
        }
        
        [validFiles addObject:fileName];
        struct dylibInfo info = {0};
        
        // Try 32-bit format first
        if ([self getDylibVersion86:fileName] != -1) {
            info.current_version = self.currentDylib.current_version;
            info.compatibility_version = self.currentDylib.compatibility_version;
            info.timestamp = self.currentDylib.timestamp;
            strcpy(info.type, "x86");
        }
        // Then try 64-bit format
        else if ([self getDylibVersion64:fileName] != -1) {
            info.current_version = self.currentDylib.current_version;
            info.compatibility_version = self.currentDylib.compatibility_version;
            info.timestamp = self.currentDylib.timestamp;
            strcpy(info.type, "x64");
        }
        else {
            // Skip files we can't read
            continue;
        }
        
        strcpy(info.name, [[fileName lastPathComponent] UTF8String]);
        [self.versionInfoList addObject:[NSData dataWithBytes:&info length:sizeof(struct dylibInfo)]];
    }
    
    [validFiles release];
    
    if ([self.versionInfoList count] > 0) {
        [self.tableView reloadData];
    }
    
    return YES;
}

@end
