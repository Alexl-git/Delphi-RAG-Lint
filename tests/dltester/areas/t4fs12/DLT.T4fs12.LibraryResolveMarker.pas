unit DLT.T4fs12.LibraryResolveMarker;

/// <summary>Twin of run_library_resolve_marker.ps1 (library-first resolve, lane lf-marker): a section that opts in with "libraryResolve": true while the platform library is NOT ready is resolved without it and MARKED (schema_meta.library_resolve_state, state=pending); the user is told the result is incomplete and the next WRITER run re-resolves once the library is ready (state=bound, external_stores set, external_target filled). Cases a (library missing: pending), b (nothing changed: pending kept, last_check moves, since stays), c (readers: notice, JSON field, no write), d (library ready: the pass runs and binds), e (bound: readers quiet), f (second run skips the pass) and g (a section without the key never gets a marker).</summary>
/// <remarks>Twin of run_library_resolve_marker.ps1, check for check: 27 labels. Hermetic engine copy with its own drag-lint.json on scratch folders (fixture xtyped); the library DB is indexed from the fixture, never a real DB. The 2 s pause of the runner between a and b is kept so last_check_unix can move. Category t4fs12.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_library_resolve_marker.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs12')]
  TDLT4fs12LibraryResolveMarkerTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LibraryResolveMarkerCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Winapi.Windows,
  DLT.T3s1.Common,
  DLT.WorkDir,
  DLT.T4fs12.H2Common;

const
  LabAbuilt = 'a: project DB built';
  LabAtold = 'a: the user is told the result is incomplete (library: PENDING)';
  LabApend = 'a: marker state=pending';
  LabAreason = 'a: marker names a reason';
  LabAext0 = 'a: external_target = 0 (edges are project-local)';
  LabG = 'g: no key -> no marker (ProjOff control)';
  LabBpend = 'b: still pending after a no-change run';
  LabBsince = 'b: since_unix unchanged';
  LabBlast = 'b: last_check_unix moved';
  LabBnotice = 'b: notice printed again';
  LabCverdict = 'c: info verdict = library-resolve-owed';
  LabCremedy = 'c: info remedy names --resolve-only';
  LabCstate = 'c: info carries library_resolve.state = pending';
  LabCfind = 'c: find-callers prints the library-pending NOTE (INCOMPLETE)';
  LabCsql = 'c: sql --json carries index_notes[0].kind = library-pending';
  LabCwrote = 'c: readers wrote nothing (size + mtime unchanged)';
  LabDlib = 'd: library index built';
  LabDran = 'd: the calls pass RAN although no file changed';
  LabDbound = 'd: "library: bound" reported';
  LabDstate = 'd: marker state=bound';
  LabDstores = 'd: external_stores recorded';
  LabDext = 'd: POSITIVE CONTROL external_target > 0';
  LabEverdict = 'e: info verdict = current';
  LabEfind = 'e: find-callers prints no pending NOTE';
  LabEsql = 'e: sql --json has no index_notes';
  LabFskip = 'f: second run skips the calls pass';
  LabFkept = 'f: marker still bound, since_unix kept';
  ExtCount = 'select count(*) from refs where external_target is not null and external_target <> ''''  ';
  DetailLen = 300;
  PauseMs = 2000;
  HighShift = 32;

type
  /// <summary>The runners' Stamp: byte length plus the exact 100 ns last-write time (the .NET Ticks), so a rewrite in the same millisecond still differs.</summary>
  TStamp = record
    Size: Int64;
    Ticks: Int64;
  end;

function StampOf(const pPath: string): TStamp;
var
  Info: TWin32FileAttributeData;
begin
  Result:= Default(TStamp);
  if GetFileAttributesEx(PChar(pPath), GetFileExInfoStandard, @Info) then
  begin
    Result.Size:= (Int64(Info.nFileSizeHigh) shl HighShift) or Info.nFileSizeLow;
    Result.Ticks:= (Int64(Info.ftLastWriteTime.dwHighDateTime) shl HighShift) or Info.ftLastWriteTime.dwLowDateTime;
  end;
end;

function SameStamp(const pA, pB: TStamp): Boolean;
begin
  Result:= (pA.Size = pB.Size) and (pA.Ticks = pB.Ticks);
end;
/// <summary>The first element of the "indexes" array of an `info --json` text (nil when absent); the parent owns it.</summary>
function FirstIndex(pInfo: TJSONValue): TJSONValue;
begin
  Result:= nil;
  var Arr: TJSONValue:= (if pInfo = nil then nil else pInfo.FindValue('indexes'));
  if (Arr is TJSONArray) and (TJSONArray(Arr).Count > 0) then
    Result:= TJSONArray(Arr).Items[0];
end;

procedure TDLT4fs12LibraryResolveMarkerTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var L: TH12Layout:= TH12.XtLayout('t4fs12-libmarker');
  try
    var Exe: string:= TH12.NewEngine(TT3.Exe, L.Eng, '');
    var A: string:= L.App.Replace('\', '/');
    TH12.Ascii(TPath.Combine(L.App, 'Plain.dpr'), 'program Plain;'#10#10'uses'#10'  xt_app in ''xt_app.pas'','#10'  xt_app2 in ''xt_app2.pas'';'#10#10'begin'#10'end.'#10);
    TH12.Ascii(TPath.Combine(L.Eng, 'drag-lint.json'),
      '{'#10'  "settings": { "defaultPlatform": "Win64", "maxJobs": 1 },'#10 +
      '  "indexes": { "outDir": "' + L.Out.Replace('\', '/') + '", "sections": ['#10 +
      '    { "name": "Library", "db": "library-{platform}.sqlite", "source": "registry-libraries", "platforms": ["Win64"] },'#10 +
      '    { "name": "ProjOn", "db": "projon.sqlite", "include": ["' + A + '/App.dpr"], "libraryResolve": true },'#10 +
      '    { "name": "ProjOff", "db": "projoff.sqlite", "include": ["' + A + '/Plain.dpr"] }'#10 +
      '  ] }'#10'}'#10);
    var ProjOn: string:= TPath.Combine(L.Out, 'projon.sqlite');
    var LibDb: string:= TPath.Combine(L.Out, 'library-Win64.sqlite');
    var Dpr: string:= TPath.Combine(L.App, 'App.dpr');
    var Code: Integer;

    // a. library missing -> pending
    var Txt: string:= TH12.Both(Exe, ['index', '--project', Dpr], L.Cwd, Code);
    FRec.Add(LabAbuilt, TFile.Exists(ProjOn), Copy(Txt, 1, DetailLen));
    FRec.Add(LabAtold, TH12.Match(Txt, 'library: PENDING'), Copy(Txt, 1, DetailLen));
    var M1: string:= TH12.Meta(Exe, ProjOn, 'library_resolve_state', L.Cwd);
    var J1: TJSONValue:= (if M1 = '' then nil else TJSONObject.ParseJSONValue(M1));
    var J2: TJSONValue:= nil;
    var J3: TJSONValue:= nil;
    var J4: TJSONValue:= nil;
    var Info: TJSONValue:= nil;
    var Sj: TJSONValue:= nil;
    try
      FRec.Add(LabApend, (J1 <> nil) and (TH12.Str(J1, 'state') = 'pending'), M1);
      FRec.Add(LabAreason, (J1 <> nil) and TH12.Match(TH12.Str(J1, 'reason'), 'missing'), M1);
      FRec.Add(LabAext0, TH12.Num(Exe, ProjOn, ExtCount, L.Cwd) = 0);
      TH12.Both(Exe, ['index', '--project', TPath.Combine(L.App, 'Plain.dpr')], L.Cwd, Code);
      FRec.Add(LabG, TH12.Meta(Exe, TPath.Combine(L.Out, 'projoff.sqlite'), 'library_resolve_state', L.Cwd) = '');
      Sleep(PauseMs);

      // b. still missing, nothing changed -> pending kept, last_check moves, since stays
      Txt:= TH12.Both(Exe, ['index', '--project', Dpr], L.Cwd, Code);
      J2:= TJSONObject.ParseJSONValue(TH12.Meta(Exe, ProjOn, 'library_resolve_state', L.Cwd));
      FRec.Add(LabBpend, TH12.Str(J2, 'state') = 'pending');
      FRec.Add(LabBsince, TH12.Int(J2, 'since_unix') = TH12.Int(J1, 'since_unix'), TH12.Str(J1, 'since_unix') + ' vs ' + TH12.Str(J2, 'since_unix'));
      FRec.Add(LabBlast, TH12.Int(J2, 'last_check_unix') > TH12.Int(J1, 'last_check_unix'), TH12.Str(J1, 'last_check_unix') + ' -> ' + TH12.Str(J2, 'last_check_unix'));
      FRec.Add(LabBnotice, TH12.Match(Txt, 'library: PENDING'), Copy(Txt, 1, DetailLen));

      // c. readers: notice, JSON field, and NO write
      var Before: TStamp:= StampOf(ProjOn);
      Info:= TH12.JsonOf(TH12.Both(Exe, ['info', '--json', '--db', ProjOn], L.Cwd, Code));
      var Ij: TJSONValue:= FirstIndex(Info);
      FRec.Add(LabCverdict, TH12.Str(Ij, 'verdict') = 'library-resolve-owed', TH12.Str(Ij, 'verdict'));
      FRec.Add(LabCremedy, TH12.Match(TH12.Str(Ij, 'remedy'), '--resolve-only'), TH12.Str(Ij, 'remedy'));
      FRec.Add(LabCstate, TH12.Str(Ij, 'library_resolve.state') = 'pending');
      var Fc: string:= TH12.Both(Exe, ['query', 'find-callers', '--name', 'Go', '--db', ProjOn], L.Cwd, Code);
      FRec.Add(LabCfind, TH12.Match(Fc, 'library-bound edges pending') and TH12.Match(Fc, 'INCOMPLETE'), Copy(Fc, 1, DetailLen));
      var Sq: string:= TH12.Out(Exe, ['sql', '--db', ProjOn, '--json', '--query', 'select 1'], L.Cwd);
      Sj:= TH12.JsonOf(Sq);
      var Notes: TJSONValue:= (if Sj = nil then nil else Sj.FindValue('index_notes'));
      var NoteKind: string:= '';
      if Notes is TJSONArray then
      begin
        if TJSONArray(Notes).Count > 0 then
          NoteKind:= TH12.Str(TJSONArray(Notes).Items[0], 'kind');
      end
      else if Notes is TJSONObject then
        NoteKind:= TH12.Str(Notes, 'kind');
      FRec.Add(LabCsql, (Notes <> nil) and (NoteKind = 'library-pending'), Copy(Sq, 1, DetailLen));
      FRec.Add(LabCwrote, SameStamp(StampOf(ProjOn), Before));
      FreeAndNil(Info);

      // d. library becomes ready; a plain writer run re-resolves with no file changed
      TH12.Both(Exe, ['index', L.Lib, '--db', LibDb, '--platform', 'Win64'], L.Cwd, Code);
      FRec.Add(LabDlib, TFile.Exists(LibDb));
      Txt:= TH12.Both(Exe, ['index', '--project', Dpr], L.Cwd, Code);
      FRec.Add(LabDran, not TH12.Match(Txt, 'stage: calls -- skipped'), Copy(Txt, 1, DetailLen));
      FRec.Add(LabDbound, TH12.Match(Txt, 'library: bound'), Copy(Txt, 1, DetailLen));
      J3:= TJSONObject.ParseJSONValue(TH12.Meta(Exe, ProjOn, 'library_resolve_state', L.Cwd));
      FRec.Add(LabDstate, TH12.Str(J3, 'state') = 'bound');
      FRec.Add(LabDstores, TH12.Match(TH12.Meta(Exe, ProjOn, 'external_stores', L.Cwd), 'library-Win64'));
      FRec.Add(LabDext, TH12.Num(Exe, ProjOn, ExtCount, L.Cwd) > 0);

      // e. bound -> readers quiet
      Info:= TH12.JsonOf(TH12.Both(Exe, ['info', '--json', '--db', ProjOn], L.Cwd, Code));
      FRec.Add(LabEverdict, TH12.Str(FirstIndex(Info), 'verdict') = 'current', TH12.Str(FirstIndex(Info), 'verdict'));
      Fc:= TH12.Both(Exe, ['query', 'find-callers', '--name', 'Go', '--db', ProjOn], L.Cwd, Code);
      FRec.Add(LabEfind, not TH12.Match(Fc, 'library-bound edges pending'), Copy(Fc, 1, DetailLen));
      FreeAndNil(Sj);
      Sq:= TH12.Out(Exe, ['sql', '--db', ProjOn, '--json', '--query', 'select 1'], L.Cwd);
      Sj:= TH12.JsonOf(Sq);
      FRec.Add(LabEsql, (Sj <> nil) and (Sj.FindValue('index_notes') = nil), Copy(Sq, 1, DetailLen));

      // f. a second plain run is a no-op for the pass and keeps since_unix
      Txt:= TH12.Both(Exe, ['index', '--project', Dpr], L.Cwd, Code);
      FRec.Add(LabFskip, TH12.Match(Txt, 'stage: calls -- skipped'), Copy(Txt, 1, DetailLen));
      J4:= TJSONObject.ParseJSONValue(TH12.Meta(Exe, ProjOn, 'library_resolve_state', L.Cwd));
      FRec.Add(LabFkept, (TH12.Str(J4, 'state') = 'bound') and (TH12.Int(J4, 'since_unix') = TH12.Int(J3, 'since_unix')));
    finally
      J1.Free;
      J2.Free;
      J3.Free;
      J4.Free;
      Info.Free;
      Sj.Free;
    end;
  finally
    TDLWorkDir.Drop(L.Root);
  end;
end;

procedure TDLT4fs12LibraryResolveMarkerTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs12LibraryResolveMarkerTest.T1LibraryResolveMarkerCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LibraryResolveMarkerCheck', [LabAbuilt, LabAtold, LabApend, LabAreason, LabAext0, LabG, LabBpend, LabBsince, LabBlast, LabBnotice,
    LabCverdict, LabCremedy, LabCstate, LabCfind, LabCsql, LabCwrote, LabDlib, LabDran, LabDbound, LabDstate, LabDstores, LabDext,
    LabEverdict, LabEfind, LabEsql, LabFskip, LabFkept]);
  TDUnitX.RegisterTestFixture(TDLT4fs12LibraryResolveMarkerTest);

end.
