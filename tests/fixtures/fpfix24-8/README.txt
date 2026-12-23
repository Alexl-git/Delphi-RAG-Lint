FPFIX24-8 P2-alt fixture. Index it: drag-lint index <this dir> --db <scratch>.sqlite, then lint-all --db <scratch>.sqlite --library-db none --rule doc-drift.
Expected: DecodeIt (line 5) has NO 'documented <exception cref=EEncodingError> but the body never raises it' (engine tag 'via System.SysUtils.TEncoding.GetString' and the body calls GetString);
NoDecode (line 9) STILL reports 'EFooError' (control: the via routine is not called). Engine 2.3.0 reports both.
