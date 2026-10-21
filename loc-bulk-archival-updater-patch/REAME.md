## LOC Batch AO Update Patch

This is an internal plugin to make it possible to run the bulk archival
object spreadsheet update job without creating a cascade of long-
running database rollbacks. 

This can be jettisoned whenever ArchivesSpace releases the parallel 
fix in this PR:

https://github.com/archivesspace/archivesspace/pull/4149
