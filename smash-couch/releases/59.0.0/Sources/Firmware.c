// Read ZIP entries through the system libarchive. Never extract an archive path.
// The caller supplies a new private directory. Only Switch content IDs become filenames.
#include <stdint.h>
#include <limits.h>
#include <string.h>
#include <ctype.h>
#include <sys/stat.h>
#include <fcntl.h>
#include <unistd.h>
#include <stdio.h>
struct archive;
struct archive_entry;
extern struct archive *archive_read_new(void);
extern int archive_read_support_format_zip(struct archive *);
extern int archive_read_open_filename(struct archive *,const char *,size_t);
extern int archive_read_next_header(struct archive *,struct archive_entry **);
extern const char *archive_entry_pathname(struct archive_entry *);
extern int archive_entry_filetype(struct archive_entry *);
extern int64_t archive_entry_size(struct archive_entry *);
extern ssize_t archive_read_data(struct archive *,void *,size_t);
extern int archive_read_free(struct archive *);

int import_firmware(const char *zip,const char *root) {
    struct archive *a=archive_read_new();
    if (!a) return 0;
    int count=0, entries=0, status=0, rc, fd=-1;
    int64_t total=0;
    struct archive_entry *e;
    if (archive_read_support_format_zip(a) || archive_read_open_filename(a,zip,65536)) goto done;
    while ((rc=archive_read_next_header(a,&e))==0) {
        if (++entries>8192) goto done;
        const char *path=archive_entry_pathname(e);
        if (!path || path[0]=='/' || strstr(path,"../") || strchr(path,'\\')) goto done;
        if (archive_entry_filetype(e)==S_IFDIR) continue;
        if (archive_entry_filetype(e)!=S_IFREG) goto done;
        if (!strncmp(path,"__MACOSX/",9)) continue;
        char name[PATH_MAX],folder[PATH_MAX],file[PATH_MAX];
        if (strlen(path)>=sizeof name) goto done;
        strcpy(name,path);
        size_t len=strlen(name);
        if (len>3 && !strcmp(name+len-3,"/00")) name[len-3]=0;
        char *id=strrchr(name,'/');
        id=id?id+1:name;
        if (!strstr(id,".nca")) continue;
        if (strlen(id)<36 || (strcmp(id+32,".nca") && strcmp(id+32,".cnmt.nca"))) goto done;
        for (int i=0;i<32;i++) {
            if (!isxdigit((unsigned char)id[i])) goto done;
            id[i]=(char)tolower((unsigned char)id[i]);
        }
        id[32]=0;
        int64_t size=archive_entry_size(e);
        if (size<3072 || size>1073741824 || (total+=size)>4294967296LL) goto done;
        if (snprintf(folder,sizeof folder,"%s/%s.nca",root,id)>=(int)sizeof folder ||
            snprintf(file,sizeof file,"%s/00",folder)>=(int)sizeof file || mkdir(folder,0700)) goto done;
        fd=open(file,O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW,0600);
        if (fd<0) goto done;
        char buf[65536];
        ssize_t n;
        while ((n=archive_read_data(a,buf,sizeof buf))>0) {
            if ((size-=n)<0 || write(fd,buf,n)!=n) goto done;
        }
        int err=close(fd); fd=-1;
        if (err || n<0 || size) goto done;
        count++;
    }
    if (rc==1 && count>=2) status=count;
done:
    if (fd>=0) close(fd);
    archive_read_free(a);
    return status;
}
