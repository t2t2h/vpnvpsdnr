// يستبدل مؤشرات sendto/recvfrom/recv/close في ملفات التطبيق فقط (داخل .app)،
// بدون Substrate. مكتبات النظام لا تُلمس.
#include "SHNet.h"
#include <dlfcn.h>
#include <mach-o/dyld.h>
#include <mach-o/loader.h>
#include <mach-o/nlist.h>
#include <mach/mach.h>
#include <string.h>

static const struct { const char *name; void *hook; } hooks[] = {
    {"_sendto", (void *)sh_sendto}, {"_recvfrom", (void *)sh_recvfrom},
    {"_recv", (void *)sh_recv},     {"_close", (void *)sh_close},
};

static void rebind(const struct mach_header *mh, intptr_t slide) {
    Dl_info self, info;
    if (!dladdr((const void *)rebind, &self) || !dladdr(mh, &info)) return;
    if (info.dli_fbase == self.dli_fbase || !info.dli_fname || !strstr(info.dli_fname, ".app/")) return;

    const struct mach_header_64 *h = (const void *)mh;
    const struct segment_command_64 *linkedit = NULL;
    const struct symtab_command *st = NULL;
    const struct dysymtab_command *dst = NULL;
    const struct load_command *lc = (const void *)(h + 1);
    for (uint32_t i = 0; i < h->ncmds; i++, lc = (const void *)((const char *)lc + lc->cmdsize)) {
        if (lc->cmd == LC_SEGMENT_64 && !strcmp(((const struct segment_command_64 *)lc)->segname, SEG_LINKEDIT))
            linkedit = (const void *)lc;
        else if (lc->cmd == LC_SYMTAB) st = (const void *)lc;
        else if (lc->cmd == LC_DYSYMTAB) dst = (const void *)lc;
    }
    if (!linkedit || !st || !dst) return;

    uintptr_t base = (uintptr_t)slide + linkedit->vmaddr - linkedit->fileoff;
    const struct nlist_64 *syms = (const void *)(base + st->symoff);
    const char *strs = (const char *)(base + st->stroff);
    const uint32_t *ind = (const void *)(base + dst->indirectsymoff);

    lc = (const void *)(h + 1);
    for (uint32_t i = 0; i < h->ncmds; i++, lc = (const void *)((const char *)lc + lc->cmdsize)) {
        if (lc->cmd != LC_SEGMENT_64) continue;
        const struct segment_command_64 *seg = (const void *)lc;
        const struct section_64 *sec = (const void *)(seg + 1);
        for (uint32_t j = 0; j < seg->nsects; j++, sec++) {
            uint32_t type = sec->flags & SECTION_TYPE;
            if (type != S_LAZY_SYMBOL_POINTERS && type != S_NON_LAZY_SYMBOL_POINTERS) continue;
            void **ptrs = (void **)((uintptr_t)slide + sec->addr);
            for (uint32_t k = 0; k < sec->size / sizeof(void *); k++) {
                uint32_t idx = ind[sec->reserved1 + k];
                if (idx & (INDIRECT_SYMBOL_ABS | INDIRECT_SYMBOL_LOCAL)) continue;
                const char *name = strs + syms[idx].n_un.n_strx;
                for (size_t m = 0; m < sizeof hooks / sizeof hooks[0]; m++) {
                    if (strcmp(name, hooks[m].name) || ptrs[k] == hooks[m].hook) continue;
                    if (vm_protect(mach_task_self(), (vm_address_t)&ptrs[k], sizeof(void *), 0,
                                   VM_PROT_READ | VM_PROT_WRITE | VM_PROT_COPY) != KERN_SUCCESS) continue;
                    ptrs[k] = hooks[m].hook;
                    if (!strcmp(seg->segname, "__DATA_CONST"))
                        vm_protect(mach_task_self(), (vm_address_t)&ptrs[k], sizeof(void *), 0, VM_PROT_READ);
                }
            }
        }
    }
}

void sh_net_install(void) {
    static int done;
    if (done) return;
    done = 1;
    _dyld_register_func_for_add_image(rebind);  // للملفات المحملة الآن ولاحقاً
}
