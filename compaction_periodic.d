#!/usr/sbin/dtrace -Cs

/*
 * Copyright (c) 2026, Oracle and/or its affiliates.
 * DO NOT ALTER OR REMOVE COPYRIGHT NOTICES OR THIS FILE HEADER.
 *
 * This code is free software; you can redistribute it and/or modify it
 * under the terms of the GNU General Public License version 2 only, as
 * published by the Free Software Foundation.
 *
 * This code is distributed in the hope that it will be useful, but WITHOUT
 * ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or
 * FITNESS FOR A PARTICULAR PURPOSE.  See the GNU General Public License
 * version 2 for more details (a copy is included in the LICENSE file that
 * accompanied this code).
 *
 * You should have received a copy of the GNU General Public License version
 * 2 along with this work; if not, see <https://www.gnu.org/licenses/>.
 *
 * Please contact Oracle, 500 Oracle Parkway, Redwood Shores, CA 94065 USA
 * or visit www.oracle.com if you need additional information or have any
 * questions.
 */

/*
 * Author: Imran Khan.
 * Purpose: Summarize memory compaction data at periodic intervals.
 *          Reports only when compaction activity is detected.
 * Usage: dtrace -C -s compaction_periodic.d <interval in secs>
 *        (interval defaults to 10 seconds if not specified)
 * Prerequisites: Refer to the file compaction_example.txt
 * Sample output: Refer to the file compaction_example.txt
 */

/*
 * min_kernel 4.14.35-2042,5.4.17,5.15.0-200.103.1,6.12.0-0.0.1
 */

#pragma D option quiet
#pragma D option defaultargs

#if defined(uek8)
dtrace:::BEGIN
{
    interval = $1 ? $1 : 10;
    printf("Starting compaction monitor in periodic mode : %d seconds interval (reports only on activity)\n", interval);
    printf("%-25s %-12s %10s %10s %10s %10s %10s %10s %10s %10s %10s %10s %10s\n",
            "[Time]", "[TASK]", "MIso", "MScn", "MTkn", "FFIso", "FFScn", "FFTkn",
            "FIso", "FScn", "FTkn", "MigOK", "MigFail");
}
#else
dtrace:::BEGIN
{
    interval = $1 ? $1 : 10;
    printf("Starting compaction monitor in periodic mode : %d seconds interval (reports only on activity)\n", interval);
    printf("%-25s %-12s %10s %10s %10s %10s %10s %10s %10s %10s\n",
            "[Time]", "[TASK]", "MIso", "MScn", "MTkn", "FIso", "FScn", "FTkn", "MigOK", "MigFail");
}
#endif

sdt:compaction::mm_compaction_isolate_migratepages
{
    @cnt[execname] = count();
    @sc [execname] = sum((uint64_t)arg2);
    @tk [execname] = sum((uint64_t)arg3);
    isolate_migratepages++;
}

sdt:compaction::mm_compaction_isolate_freepages
{
    @fcnt[execname] = count();
    @fsc [execname] = sum((uint64_t)arg2);
    @ftk [execname] = sum((uint64_t)arg3);
    isolate_freepages++;
}

#if defined(uek8)
sdt:compaction::mm_compaction_fast_isolate_freepages
{
    @ffcnt[execname] = count();
    @ffsc [execname] = sum((uint64_t)arg2);
    @fftk [execname] = sum((uint64_t)arg3);
    fast_isolate_freepages++;
}
#endif

sdt:compaction::mm_compaction_migratepages
{
    @migrate_count[execname] = count();
    @migrate_success [execname] = sum((uint64_t)arg0);
    @migrate_failed [execname] = sum((uint64_t)arg1);
}

#if defined(uek8)
tick-1s
/((isolate_freepages || isolate_migratepages || fast_isolate_freepages) &&
 (((timestamp / 1000000000) % interval) == 0))/
#else
tick-1s
/((isolate_freepages || isolate_migratepages) &&
 (((timestamp / 1000000000) % interval) == 0))/
#endif
{
    printf("%-25Y\n", walltimestamp);
#if defined(uek8)
    printa("                         %-12s %10@d %10@d %10@d %10@d %10@d %10@d %10@d %10@d %10@d %10@d %10@d\n",
            @cnt, @sc, @tk, @ffcnt, @ffsc, @fftk, @fcnt, @fsc, @ftk, @migrate_success, @migrate_failed);
    fast_isolate_freepages = 0;
    trunc(@ffcnt);
    trunc(@ffsc);
    trunc(@fftk);
#else
    printa("                         %-12s %10@d %10@d %10@d %10@d %10@d %10@d %10@d %10@d\n",
            @cnt, @sc, @tk, @fcnt, @fsc, @ftk, @migrate_success, @migrate_failed);
#endif
    isolate_freepages = 0;
    isolate_migratepages = 0;
    trunc(@cnt);
    trunc(@sc);
    trunc(@tk);
    trunc(@fcnt);
    trunc(@fsc);
    trunc(@ftk);
    trunc(@migrate_success);
    trunc(@migrate_failed);
}
