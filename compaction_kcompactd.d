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
 * Purpose: Periodically report per-node kcompactd wakeup counts and
 *          run durations. Each kcompactdN thread is reported separately.
 *
 *   Wakeups   - times kcompactd was asked to wake up (mm_compaction_wakeup_kcompactd)
 *   Runs      - times kcompactd actually started a compaction pass (mm_compaction_kcompactd_wake)
 *   Total(us) - total microseconds spent running across all passes in the interval
 *   Avg(us)   - average microseconds per pass in the interval
 *
 * Usage: dtrace -C -s compaction_kcompactd.d [interval_secs]
 *        interval defaults to 10 seconds if not provided.
 *
 * Prerequisites: Refer to the file compaction_example.txt
 * Sample output: Refer to the file compaction_example.txt
 */

/*
 * min_kernel 4.14.35-2042,5.4.17,5.15.0-200.103.1,6.12.0-0.0.1
 */

#pragma D option quiet
#pragma D option defaultargs

dtrace:::BEGIN
{
    interval = $1 ? $1 : 10;
    printf("Monitoring kcompactd per-node activity, interval: %d seconds (reports only on activity)\n\n",
           interval);
    printf("%-25s %-12s %10s %10s %15s %15s\n",
           "[Time]", "[Thread]", "Wakeups", "Runs", "Total(us)", "Avg(us)");
}

/*
 * mm_compaction_wakeup_kcompactd: fired by the caller (allocator, oom, etc.)
 * that is requesting kcompactd to wake up.
 *
 * TP_PROTO(int nid, int order, enum zone_type highest_zoneidx)
 *   arg0 = nid
 *   arg1 = order
 *   arg2 = highest_zoneidx
 */
sdt:compaction::mm_compaction_wakeup_kcompactd
{
    this->key = strjoin("kcompactd", lltostr(arg0));
    @wakeups[this->key] = count();
    activity = 1;
}

/*
 * mm_compaction_kcompactd_wake: fired inside the kcompactd thread itself
 * just after it wakes and before it starts scanning. Record the start
 * timestamp keyed by nid to measure duration at sleep time.
 *
 * TP_PROTO(int nid, int order, enum zone_type highest_zoneidx)
 *   arg0 = nid
 *   arg1 = order
 *   arg2 = highest_zoneidx
 */
sdt:compaction::mm_compaction_kcompactd_wake
{
    start_ts[arg0] = timestamp;
    this->key = strjoin("kcompactd", lltostr(arg0));
    @runs[this->key] = count();
    activity = 1;
}

/*
 * mm_compaction_kcompactd_sleep: fired inside the kcompactd thread just
 * before it goes back to sleep. Compute elapsed time since last wake.
 *
 * TP_PROTO(int nid)
 *   arg0 = nid
 */
sdt:compaction::mm_compaction_kcompactd_sleep
/start_ts[arg0]/
{
    this->elapsed_us = (timestamp - start_ts[arg0]) / 1000;
    this->key = strjoin("kcompactd", lltostr(arg0));
    @runtime_us[this->key] = sum(this->elapsed_us);
    @avgtime_us[this->key] = avg(this->elapsed_us);
    start_ts[arg0] = 0;
}

tick-1s
/activity && (((timestamp / 1000000000) % interval) == 0)/
{
    printf("%-25Y\n", walltimestamp);
    printa("                          %-12s %10@d %10@d %15@d %15@d\n",
           @wakeups, @runs, @runtime_us, @avgtime_us);
    activity = 0;
    trunc(@wakeups);
    trunc(@runs);
    trunc(@runtime_us);
    trunc(@avgtime_us);
}
