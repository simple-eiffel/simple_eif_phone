/* Mac-side probe for the iPadOS shell: start Eiffel's GE_main on a thread the
   collector did not create (as UIKit will), with plain pthread_create (no gc.h
   redirect). REGISTER=1: GC_INIT on the first thread, and gc.h turns pthread_create into
   GC_pthread_create, which registers the new thread. */
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
extern int GE_main(int argc, char **argv);
#ifdef REGISTER
#define GC_THREADS
#include "gc.h"
#endif
static void *eiffel_thread(void *arg)
{
	char *argv[] = { "probe", NULL };
#ifdef REGISTER
#endif
	fprintf(stderr, "shell: GE_main start\n"); GE_main(1, argv); fprintf(stderr, "shell: GE_main returned\n");
#ifdef REGISTER
#endif
	return NULL;
}
int main(void)
{
	pthread_t t;
	pthread_attr_t a;
#ifdef REGISTER
	GC_INIT();
	GC_allow_register_threads();
#endif
	pthread_attr_init(&a);
	pthread_attr_setstacksize(&a, 16 * 1024 * 1024);
	if (pthread_create(&t, &a, eiffel_thread, NULL) != 0) { puts("no thread"); return 1; }
	pthread_join(t, NULL);
	puts("host: Eiffel thread joined");
	return 0;
}
