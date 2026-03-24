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
 * Purpose: Track direct memory compaction invocations at periodic intervals.
 *          Reports only when direct compaction activity is detected.
 * Usage: dtrace -C -s compaction_direct.d <interval in secs>
 *        (interval defaults to 10 seconds if not specified)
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
    printf("Starting compaction monitor to track direct compactions : %d seconds interval (reports only on activity)\n", interval);
}

sdt:compaction::mm_compaction_try_to_compact_pages
{
    @direct_compaction[stack(), arg0] = count();
    direct_compaction_seen = 1;
}

tick-1s
/((direct_compaction_seen) &&
  (((timestamp / 1000000000) % interval) == 0))/
{
    printa(@direct_compaction);
    direct_compaction_seen = 0;
    trunc(@direct_compaction);
}
