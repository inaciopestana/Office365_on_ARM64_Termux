/* revtest.exe HOST...: times an HTTPS request with revocation checking, as Office does, and then each certificate by itself */
#include <windows.h>
#include <winhttp.h>
#include <wincrypt.h>
#include <stdio.h>
static void ext(PCCERT_CONTEXT c, LPCSTR oid, const char *name)
{
    BYTE buf[8192]; DWORD n = sizeof(buf), i; CRYPT_URL_ARRAY *a = (void *)buf;
    if (!CryptGetObjectUrl(oid, (void *)c, 0, a, &n, NULL, NULL, NULL)) return;
    for (i = 0; i < a->cUrl; i++) printf("      %s %ls\n", name, a->rgwszUrl[i]);
}
int main(int argc, char **argv)
{
    int k; setvbuf(stdout, NULL, _IONBF, 0);
    for (k = 1; k < argc; k++) {
        WCHAR h[256]; DWORD t, e = 0, on = WINHTTP_ENABLE_SSL_REVOCATION, n = sizeof(void *), i; HINTERNET s, c, r; PCCERT_CONTEXT cert = NULL; PCCERT_CHAIN_CONTEXT ch; CERT_CHAIN_PARA cp = { sizeof(cp) };
        MultiByteToWideChar(CP_ACP, 0, argv[k], -1, h, 256);
        s = WinHttpOpen(L"revtest", WINHTTP_ACCESS_TYPE_NO_PROXY, NULL, NULL, 0); c = WinHttpConnect(s, h, 443, 0);
        r = WinHttpOpenRequest(c, L"GET", L"/", NULL, NULL, NULL, WINHTTP_FLAG_SECURE);
        WinHttpSetTimeouts(r, 300000, 300000, 300000, 300000);
        if (!getenv("NOREV") && !WinHttpSetOption(r, WINHTTP_OPTION_ENABLE_FEATURE, &on, sizeof(on))) printf("option failed %lu\n", GetLastError());
        t = GetTickCount();
        if (!WinHttpSendRequest(r, NULL, 0, NULL, 0, 0, 0)) e = GetLastError();
        printf("REQUEST %s: %lu ms, error %lu\n", argv[k], GetTickCount() - t, e);
        if (getenv("CERTS") && !e && WinHttpQueryOption(r, WINHTTP_OPTION_SERVER_CERT_CONTEXT, &cert, &n) && CertGetCertificateChain(NULL, cert, NULL, cert->hCertStore, &cp, 0, NULL, &ch)) {
            for (i = 0; i < ch->rgpChain[0]->cElement; i++) {
                PCCERT_CONTEXT x = ch->rgpChain[0]->rgpElement[i]->pCertContext; char nm[300]; CERT_REVOCATION_PARA rp = { sizeof(rp) }; CERT_REVOCATION_STATUS st = { sizeof(st) }; BOOL ok; void *v = (void *)x;
                CertGetNameStringA(x, CERT_NAME_SIMPLE_DISPLAY_TYPE, 0, NULL, nm, sizeof(nm)); printf("  cert %lu: %s\n", i, nm);
                ext(x, URL_OID_CERTIFICATE_OCSP, "OCSP"); ext(x, URL_OID_CERTIFICATE_CRL_DIST_POINT, "CRL ");
                if (i + 1 >= ch->rgpChain[0]->cElement) break;
                rp.pIssuerCert = ch->rgpChain[0]->rgpElement[i + 1]->pCertContext;
                t = GetTickCount(); ok = CertVerifyRevocation(X509_ASN_ENCODING, CERT_CONTEXT_REVOCATION_TYPE, 1, &v, 0, &rp, &st);
                printf("      revocation: %lu ms, %s %08lx\n", GetTickCount() - t, ok ? "good" : "FAILED", st.dwError);
            }
        }
        WinHttpCloseHandle(r); WinHttpCloseHandle(c); WinHttpCloseHandle(s);
    }
    return 0;
}
