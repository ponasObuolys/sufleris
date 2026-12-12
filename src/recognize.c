#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <whisper.h>
#include <ggml-backend.h>
int main(int argc, char **argv){
    if(argc < 2) return 1;
    ggml_backend_load_all();
    struct whisper_context_params p = whisper_context_default_params();
    p.use_gpu = argc < 3;
    struct whisper_context *ctx = whisper_init_from_file_with_params(argv[1],p);
    if(!ctx) return 2;
    struct whisper_full_params f = whisper_full_default_params(WHISPER_SAMPLING_GREEDY);
    f.language = "lt";
    f.greedy.best_of = 1;
    f.print_progress = f.print_realtime = f.print_timestamps = f.print_special = false;
    f.suppress_nst = f.no_context = true;
    f.temperature_inc = 0;
    f.n_threads = 5;
    f.max_tokens = 65;
    float samples[16000*8];
    int n;
    puts("OK"); fflush(stdout);
    while(fread(&n,4,1,stdin)==1 && n>0 && n<=16000*8){
        if(fread(samples,sizeof(float),n,stdin)!=(size_t)n) break;
        if (n < 112000) { memset(samples+n, 0, 9600*sizeof(float)); n+=9600; }
        f.audio_ctx = 576;
        if(whisper_full(ctx,f,samples,n)) return 3;
        char line[8192]={0};
        for(int i=0;i<whisper_full_n_segments(ctx);i++){
            const char *s = whisper_full_get_segment_text(ctx,i);
            if(s) strlcat(line,s,sizeof(line));
        }
        for(char *s=line;*s;s++) if(*s=='\n'||*s=='\r') *s=' ';
        puts(line); fflush(stdout);
    }
    whisper_free(ctx);
    return 0;
}
