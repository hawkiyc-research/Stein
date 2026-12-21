// Build-time utility only. The signer SPI is never linked into either application.
// Use Security's in-memory PKCS#12 import on the build host (macOS 15 or later).
#import <Foundation/Foundation.h>
#import <Security/Security.h>
#import <CommonCrypto/CommonDigest.h>

typedef struct __SecCodeSigner *SecCodeSignerRef;
extern const CFStringRef kSecCodeSignerIdentity, kSecCodeSignerIdentifier;
OSStatus SecCodeSignerCreate(CFDictionaryRef, SecCSFlags, SecCodeSignerRef *);
OSStatus SecCodeSignerAddSignature(SecCodeSignerRef, SecStaticCodeRef, SecCSFlags);

static void check(OSStatus status, const char *step) {
    if (status == errSecSuccess) return;
    fprintf(stderr, "%s failed (%d)\n", step, (int)status);
    exit(1);
}

static NSData *passwordData(NSData *input, NSString *mode, NSString *pin) {
    NSMutableDictionary *query = [@{
        (__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
        (__bridge id)kSecAttrService: @"app.stein.release-signing",
        (__bridge id)kSecAttrAccount: pin,
    } mutableCopy];
    if ([mode isEqualToString:@"local"]) {
        query[(__bridge id)kSecReturnData] = @YES;
        CFTypeRef result = NULL;
        check(SecItemCopyMatching((__bridge CFDictionaryRef)query, &result), "Read signing password");
        return CFBridgingRelease(result);
    }
    if (input.length <= 64) exit(2);
    NSData *password = [input subdataWithRange:NSMakeRange(0,64)];
    if ([mode isEqualToString:@"initialize"]) {
        query[(__bridge id)kSecValueData] = password;
        query[(__bridge id)kSecAttrLabel] = @"Stein release signing";
        check(SecItemAdd((__bridge CFDictionaryRef)query, NULL), "Create signing password");
    }
    return password;
}

int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc < 3 || (argc-3)%2) return 2;
        NSString *mode = @(argv[1]), *pin = @(argv[2]);
        if (![@[@"check",@"initialize",@"local",@"lab"] containsObject:mode] || pin.length != 64) return 2;
        if ([mode isEqualToString:@"local"]) {
            NSDictionary *allowed = @{
                @"app.stein.Stein": @"/Stein.app",
                @"app.stein.SteinUpdater": @"/SteinUpdater.app",
                @"app.stein.Stein.login": @"/Stein.app/Contents/MacOS/SteinLogin",
                @"app.stein.Stein.askpass": @"/Stein.app/Contents/Helpers/SteinAskPass.app"
            };
            for (int i=3; i<argc; i+=2) {
                NSString *suffix = allowed[@(argv[i+1])];
                if (!suffix || ![[@(argv[i]) stringByResolvingSymlinksInPath] hasSuffix:suffix]) return 2;
            }
        } else if (![mode isEqualToString:@"lab"] && argc != 3) return 2;
        NSData *input = [[NSFileHandle fileHandleWithStandardInput] readDataToEndOfFile];
        NSData *pass = passwordData(input,mode,pin);
        if (pass.length != 64) return 3;
        NSUInteger offset = [mode isEqualToString:@"local"] ? 0 : pass.length;
        NSData *payload = [input subdataWithRange:NSMakeRange(offset,input.length-offset)];
        NSDictionary *options = @{
            (__bridge id)kSecImportExportPassphrase: [[NSString alloc] initWithData:pass encoding:NSASCIIStringEncoding],
            (__bridge id)kSecImportToMemoryOnly: @YES
        };
        CFArrayRef items = NULL;
        check(SecPKCS12Import((__bridge CFDataRef)payload,(__bridge CFDictionaryRef)options,&items), "Import identity");
        NSArray *identities = CFBridgingRelease(items);
        if (identities.count != 1) return 4;
        id identity = identities.firstObject[(__bridge id)kSecImportItemIdentity];
        if (!identity) return 5;
        SecCertificateRef certificate = NULL;
        check(SecIdentityCopyCertificate((__bridge SecIdentityRef)identity,&certificate),"Read certificate");
        NSData *leaf = CFBridgingRelease(SecCertificateCopyData(certificate));
        CFRelease(certificate);
        unsigned char bytes[CC_SHA256_DIGEST_LENGTH];
        CC_SHA256(leaf.bytes,(CC_LONG)leaf.length,bytes);
        NSMutableString *actual = [NSMutableString string];
        for (int i=0; i<CC_SHA256_DIGEST_LENGTH; i++) [actual appendFormat:@"%02x",bytes[i]];
        if (![actual isEqualToString:pin]) {
            fprintf(stderr,"Unexpected signing certificate\n");
            return 6;
        }
        // Sign the login executable and AskPass before sealing their parent.
        for (int i=3; i<argc; i+=2) {
            NSURL *url = [NSURL fileURLWithPath:@(argv[i])];
            NSDictionary *params = @{(__bridge id)kSecCodeSignerIdentity:identity,
                                     (__bridge id)kSecCodeSignerIdentifier:@(argv[i+1])};
            SecCodeSignerRef signer = NULL;
            check(SecCodeSignerCreate((__bridge CFDictionaryRef)params,0,&signer),"Create signer");
            SecStaticCodeRef code = NULL;
            check(SecStaticCodeCreateWithPath((__bridge CFURLRef)url,0,&code),"Open signing target");
            check(SecCodeSignerAddSignature(signer,code,0),"Sign");
            CFRelease(code);
            CFRelease(signer);
        }
        return 0;
    }
}
