#!/bin/sh
# Generate a closed, target-specific fragment/relocation manifest from the
# GNU assembler's actual ELF relocatable object and unstripped linked image.
# No compiler/disassembler heuristic and no Python dependency.
set -eu
[ "$#" -eq 3 ] || { echo "usage: runtime-link-meta.sh elf|pe directory output" >&2; exit 1; }
fmt=$1
d=$2
out=$3
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd -P)
objdump -h "$d/runtime.o" > "$d/parts.sections"
objdump -r "$d/runtime.o" > "$d/parts.relocs"
nm -n "$d/runtime-unstripped.bin" > "$d/parts.symbols"
awk -v fmt="$fmt" '
BEGIN {np=0; ne=0; ni=0; nr=0}
function fail(msg){print "runtime metadata: " msg > "/dev/stderr"; err=1; exit 1}
function hex(s,  n,i,c) {
    sub(/^0x/,"",s); n=0
    for(i=1;i<=length(s);i++){c=index("0123456789abcdef",tolower(substr(s,i,1)))-1;if(c<0)fail("bad hex " s);n=n*16+c}
    return n
}
FILENAME==ARGV[1] && $1=="NATIVE_API" {split($2,a,","); names[ne++]=a[1];next}
FILENAME==ARGV[2] && NF==1 && $1!="EXPORTS" {imp[$1]=ni; impname[ni++]=$1;next}
FILENAME==ARGV[3] && $1~/^[0-9]+$/ && ($2==".text" || $2~/^\.text\.rt_/) {
    key=$2; part[key]=np; pname[np]=key
    sz[np]=hex($3); split($7,a,"\\*\\*"); align[np]=2^a[2]
    if (sz[np]<=0 || align[np]>64) fail("unsupported part " key)
    np++;next
}
FILENAME==ARGV[4] && NF==3 && $1~/^[0-9a-fA-F]+$/ {
    address[$3]=hex($1)
    if($3~/^rt_part_/){key=$3;sub(/^rt_part_/,"",key);if(key=="entry") key=".text";else key=".text.rt_"key
        if(!(key in part))fail("unknown part symbol "key)
        if(part[key] in pa)fail("duplicate part "key)
        pa[part[key]]=hex($1)
    }
    next
}
FILENAME==ARGV[5] && /^RELOCATION RECORDS FOR / {
    src=$4;sub(/^\[/,"",src);sub(/\]:$/,"",src)
    if(!(src in part))fail("relocations outside runtime fragment "src)
    si=part[src];next
}
FILENAME==ARGV[5] && $2~/^R_/ {
    off=hex($1);target=$3;sub(/[+-]0x[0-9a-fA-F]+$/,"",target)
    if($2!="R_X86_64_PC32" && $2!="R_X86_64_PLT32")fail("unsupported relocation " $2)
    if(off+4>sz[si])fail("out-of-fragment relocation")
    # Export slots are not graph roots. Their original entry-relative values
    # are rebuilt after reachability instead of applying these PC32 records.
    if(si==0 && off>=5 && off<5+4*ne){
        if((off-5)%4 || !(target in part))fail("invalid export relocation")
        en=(off-5)/4; if(en in ep)fail("duplicate export relocation")
        ep[en]=part[target]; next
    }
    if(target in part) dest=part[target]
    else if(target==".bss" || target=="bjs_main")dest=-1
    else if(target~/^__imp_/ && fmt=="pe"){
        sub(/^__imp_/,"",target)
        if(!(target in imp) || $3!~/-0x0*4$/)fail("unknown import/addend " $3)
        dest=-2-imp[target]
    }else fail("unsupported target "$3)
    if((si SUBSEP off) in seen)fail("duplicate relocation")
    seen[si,off]=1
    rr[si,rc[si]+0]=off; rt[si,rc[si]+0]=dest; rc[si]++;nr++
}
END {
    if(err)exit 1
    if(np<50 || np>256 || ne>128 || ni>32 || nr>4096)fail("bad manifest count")
    if(!(0 in pa) || pa[0]!=address["_start"])fail("entry not first")
    base=pa[0]; n=0; last=0
    print "# Generated: fragment offsets from entry, sizes, alignments, relocation spans."
    printf ".balign 8\nnb_%s_link_meta:\n    .long %d,%d,%d,%d\n",fmt,np,ne,nr,ni
    for(i=0;i<np;i++){
        if(!(i in pa) || pa[i]-base<last || (pa[i]-base)%align[i])fail("invalid fragment placement "pname[i])
        last=pa[i]-base+sz[i]
        printf "    .long %d,%d,%d,%d,%d # %s\n",pa[i]-base,sz[i],align[i],n,rc[i]+0,pname[i]
        n+=rc[i]
    }
    print "# Export index -> fragment; validate against linked symbol."
    for(i=0;i<ne;i++){
        if(!(i in ep) || !(names[i] in address) || address[names[i]]<pa[ep[i]] || address[names[i]]>=pa[ep[i]]+sz[ep[i]])fail("export mismatch "names[i])
        printf "    .long %d # %s\n",ep[i],names[i]
    }
    print "# Relocation source offset, target fragment (-1 fixed, -2-index import)."
    for(i=0;i<np;i++) for(j=0;j<rc[i];j++)printf "    .long %d,%d\n",rr[i,j],rt[i,j]
    if(fmt=="pe"){
        print "nb_pe_import_names:"
        for(i=0;i<ni;i++) printf "    .asciz \"%s\"\n",impname[i]
    }
}
' "$ROOT/runtime/native_exports.inc" "$ROOT/runtime/kernel32.def" "$d/parts.sections" "$d/parts.symbols" "$d/parts.relocs" > "$out.tmp"
mv -f "$out.tmp" "$out"
