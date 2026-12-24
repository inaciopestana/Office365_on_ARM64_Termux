/* names.so: gives Office an address of Microsoft that answers.
 *
 * officeclient.microsoft.com sometimes resolves to a server that answers nobody (docs/11). Word then waits 30 s, gives up, and
 * without that first list the Sign in button does nothing. office/launcher/names.py finds an address that answers and writes
 * "address name" in the file named by OFFICE365_NAMES; this library, loaded with LD_PRELOAD only in the Office processes, makes
 * getaddrinfo() use it. Anything else (other names, IPv6 questions, an old or missing file) goes to the system as always.
 */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <errno.h>
#include <netdb.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <sys/stat.h>
#include <time.h>

#define FRESH 900   /* seconds: after that the system's own answer is used again */

typedef int (*lookup)( const char *, const char *, const struct addrinfo *, struct addrinfo ** );

static int chosen( const char *node, char *ip )
{
    const char *path = getenv( "OFFICE365_NAMES" );
    char line[320], name[256];
    struct stat st;
    int found = 0;
    FILE *f;

    if (!path || !*path || !(f = fopen( path, "re" ))) return 0;
    if (!fstat( fileno( f ), &st ) && S_ISREG( st.st_mode ) && time( NULL ) - st.st_mtime < FRESH)
        while (!found && fgets( line, sizeof(line), f ))
            found = sscanf( line, "%45s %255s", ip, name ) == 2 && !strcasecmp( name, node );
    fclose( f );
    return found;
}

__attribute__((visibility("default")))
int getaddrinfo( const char *node, const char *service, const struct addrinfo *hints, struct addrinfo **res )
{
    static lookup system_lookup;
    int saved = errno;
    char ip[46];

    if (!system_lookup && !(system_lookup = (lookup)dlsym( RTLD_NEXT, "getaddrinfo" ))) return EAI_SYSTEM;
    if (node && !(hints && (hints->ai_flags & (AI_CANONNAME | AI_NUMERICHOST | AI_PASSIVE))) && chosen( node, ip ))
    {
        struct addrinfo h;

        if (hints) h = *hints;
        else { memset( &h, 0, sizeof(h) ); h.ai_flags = AI_V4MAPPED | AI_ADDRCONFIG; }
        h.ai_flags |= AI_NUMERICHOST;
        if (!system_lookup( ip, service, &h, res )) { errno = saved; return 0; }
    }
    errno = saved;
    return system_lookup( node, service, hints, res );
}
