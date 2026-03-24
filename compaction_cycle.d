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
 * Purpose: Summarize individual memory compaction cycles.
 *          Reports a full summary for each compaction begin/end pair.
 * Usage: dtrace -C -s compaction_cycle.d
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
    printf("Starting compaction monitor to summarize individual compaction cycles\n");
}

sdt:compaction::mm_compaction_begin
{
    self->compaction_start = timestamp;
    self->migratepages_nr_scanned = 0;
    self->migratepages_nr_taken = 0;
#if defined(uek8)
    self->fast_freepages_nr_scanned = 0;
    self->fast_freepages_nr_taken = 0;
#endif
    self->freepages_nr_scanned = 0;
    self->freepages_nr_taken = 0;
    self->migrated = 0;
    self->migrate_failed = 0;
}

sdt:compaction::mm_compaction_end
{
    printf("%Y Compaction summary (%s): \n", walltimestamp, execname);
    printf("    start time: %lu \n", self->compaction_start);
    printf("    end time: %lu \n", timestamp);
    printf("    duration (usecs): %lu \n", (timestamp - self->compaction_start) / 1000);
    printf("    migratable pages scanned : %d \n", self->migratepages_nr_scanned);
    printf("    migratable pages taken : %d \n", self->migratepages_nr_taken);
#if defined(uek8)
    printf("    fast free pages scanned : %d \n", self->fast_freepages_nr_scanned);
    printf("    fast free pages taken : %d \n", self->fast_freepages_nr_taken);
#endif
    printf("    free pages scanned : %d \n", self->freepages_nr_scanned);
    printf("    free pages taken : %d \n", self->freepages_nr_taken);
    printf("    successful migration : %d \n", self->migrated);
    printf("    failed migration : %d \n", self->migrate_failed);
}

sdt:compaction::mm_compaction_isolate_migratepages
{
    self->migratepages_nr_scanned += arg2;
    self->migratepages_nr_taken += arg3;
}

sdt:compaction::mm_compaction_isolate_freepages
{
    self->freepages_nr_scanned += arg2;
    self->freepages_nr_taken += arg3;
}

#if defined(uek8)
sdt:compaction::mm_compaction_fast_isolate_freepages
{
    self->fast_freepages_nr_scanned += arg2;
    self->fast_freepages_nr_taken += arg3;
}
#endif

sdt:compaction::mm_compaction_migratepages
{
    self->migrated += arg0;
    self->migrate_failed += arg1;
}
