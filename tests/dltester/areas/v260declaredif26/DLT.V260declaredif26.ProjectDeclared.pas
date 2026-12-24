unit DLT.V260declaredif26.ProjectDeclared;

/// <summary>2.6 lane DECLAREDIF26 (rest of INBOX-g4libdecl-declared-false): a PROJECT index asks the
/// library database for the names of library units and of System. It read every miss there as proof of
/// absence, so {$IF Declared(X)} was False for a name the compiler declares itself (PAnsiChar, not
/// written in System.pas) and for a name of a used unit the library does not hold.</summary>
/// <remarks>Fixture: lib\ (registry library, Win32) holds System.pas, DlPlain.pas and Web.DlHttp.pas; app\
/// holds P.dproj with one unit per question. `index --all`, then `index --project` with --library-db.
/// A probe named PrBad.. sits under an IF the compiler answers False. LOCALAPPDATA and the Studio
/// registry are private for the run and restored.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Declared(X) in a project index: False only for a proven absence.</summary>
  [TestFixture]
  [Category('v260declaredif26')]
  TDLV260DeclaredIfTest = class
  strict private
    FRows    : string;
    FLibRows : string;
    FLog     : string;
    FOldLocal: string;
    FOldReg  : string;
    procedure Present(const pProbe: string);
    procedure Absent(const pProbe: string);
  public
    /// <summary>Builds the fixture, indexes the library and then the project, once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Restores the environment.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A name the compiler declares itself (PAnsiChar, AtomicIncrement) is declared.</summary>
    [Test] procedure P1_CompilerNamesAreDeclared;
    /// <summary>A name searched in a used unit the library does not hold keeps the no-evidence answer
    /// (declared), written plainly or with the unit name.</summary>
    [Test] procedure P2_UnseenUnitProvesNothing;
    /// <summary>Control: a name missing from units that are all held is absent.</summary>
    [Test] procedure P3_ProvenAbsenceStaysFalse;
    /// <summary>Control: names of a held library unit (used by its unscoped name, any letter case) and of
    /// a project unit are declared.</summary>
    [Test] procedure P4_HeldNamesStayDeclared;
    /// <summary>An older target has only the names its compiler had: PAnsiChar yes, UnicodeString and
    /// AtomicIncrement no; the current target has all three.</summary>
    [Test] procedure P5_CompilerNamesFollowTheTarget;
    /// <summary>An enum value of a used unit is declared, whether the unit is answered by the library
    /// database, by its project source or by the walk that indexes the library itself.</summary>
    /// <remarks>The values of an anonymous set of (a, b) are answered from source only: the index
    /// stores no symbol for them, so a library database cannot.</remarks>
    [Test] procedure P6_EnumValuesAreDeclared;
    /// <summary>Control: a value no enum has, a value of an enum nested in a class and the name inside a
    /// value's expression are not declared.</summary>
    [Test] procedure P7_OtherEnumNamesStayAbsent;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  Winapi.Windows,
  DRagLint.Preprocess.Types,
  DRagLint.Preprocess.Expr,
  DRagLint.Preprocess.Decls,
  DRagLint.Index.PPUnitSource,
  DLT.T2c4.Common,
  DLT.T4e4.Common;

const
  LocalEnv     = 'LOCALAPPDATA';
  RegEnv       = 'DRAGLINT_TEST_BDS_REGISTRY';
  ProbesSql    = 'select name from symbols where name like ''Pr%'' and kind = ''procedure'' order by 1';
  OldTarget    = 15; // Delphi 7
  CurrentTarget= 37; // Delphi 13

{ One probe: procedure pName stands under IF pCond. }
function Probe(const pCond, pName: string): string;
begin
  Result:= '{$IF ' + pCond + '}'#13#10'procedure ' + pName + ';'#13#10'{$IFEND}'#13#10;
end;

function ProbeUnit(const pUnit, pUses, pProbes: string): string;
begin
  Result:= TT4.L(['unit ' + pUnit + ';', 'interface', 'uses ' + pUses + ';']) + #13#10 + pProbes + TT4.L(['implementation', 'end.']);
end;

{ The enum questions asked of DlPlain (or a project unit of the same text). }
function EnumProbes: string;
begin
  Result:= Probe('Declared(dlkOne)', 'PrEnumFirst') + Probe('Declared(DLKTWO)', 'PrEnumValue') +
    Probe('Declared(dlkThree)', 'PrEnumLast') + Probe('Declared(dlsTwo)', 'PrEnumSet') +
    Probe('Declared(DlPlain.dlkOne)', 'PrEnumDotted') + Probe('Declared(dlkNine)', 'PrBadEnum') +
    Probe('Declared(dliOne)', 'PrBadEnumNested');
end;

procedure PutLibrary(pFx: TC4Fx);
begin
  pFx.Put('lib\System.pas', TT4.L(['unit System;', 'interface', 'implementation', 'end.']));
  pFx.Put('lib\DlPlain.pas', TT4.L(['unit DlPlain;', 'interface', 'type',
    '  TDlKind = (dlkOne, dlkTwo = Ord(5), dlkThree);', '  TDlKinds = set of (dlsOne, dlsTwo);', '  TDlHost = class', '  public type',
    '    TDlInner = (dliOne);', '  end;', 'procedure DlPlainProc;', 'implementation',
    'procedure DlPlainProc;', 'begin', 'end;', 'end.']));
  pFx.Put('lib\Web.DlHttp.pas', TT4.L(['unit Web.DlHttp;', 'interface', 'type', '  TDlStream = class', '  end;',
    'implementation', 'end.']));
  pFx.Put('lib\DlEnumUse.pas', ProbeUnit('DlEnumUse', 'DlPlain', EnumProbes + Probe('Declared(DlPlainProc)', 'PrProc')));
end;

procedure PutProject(pFx: TC4Fx);
begin
  pFx.Put('app\UIntr.pas', ProbeUnit('UIntr', 'DlPlain',
    Probe('Declared(PAnsiChar)', 'PrIntrinsic') + Probe('Declared(AtomicIncrement)', 'PrAtomic') +
    Probe('Declared(System.PAnsiChar)', 'PrSystemDotted') + Probe('not Declared(PAnsiChar)', 'PrBadIntrinsic') +
    Probe('not Declared(DlNotThere)', 'PrAbsent') + Probe('Declared(DlNotThere)', 'PrBadAbsent') +
    Probe('Declared(DlPlain.DlNotThere)', 'PrBadAbsentDotted')));
  pFx.Put('app\USeen.pas', ProbeUnit('USeen', 'DlHttp, UIntr',
    Probe('Declared(TDlStream)', 'PrScoped') + Probe('Declared(tdlstream)', 'PrCase') +
    Probe('Declared(PrAbsent)', 'PrOwn') + Probe('Declared(DlNotThere)', 'PrBadScopedAbsent')));
  pFx.Put('app\UUnseen.pas', ProbeUnit('UUnseen', 'DlOutside, DlPlain',
    Probe('Declared(TDlElsewhere)', 'PrUnseen') + Probe('Declared(DlOutside.TDlElsewhere)', 'PrUnseenDotted') +
    Probe('Declared(DlPlain.DlNotThere)', 'PrBadUnseenOther')));
  pFx.Put('app\UEnum.pas', ProbeUnit('UEnum', 'DlPlain', EnumProbes));
  pFx.Put('app\UOwnEnum.pas', TT4.L(['unit UOwnEnum;', 'interface', 'type', '  TOwnKind = (ownOne, ownTwo);', 'implementation', 'end.']));
  pFx.Put('app\UOwnUse.pas', ProbeUnit('UOwnUse', 'UOwnEnum, DlPlain',
    Probe('Declared(ownTwo)', 'PrEnumOwn') + Probe('Declared(ownNine)', 'PrBadEnumOwn')));
  pFx.Put('app\P.dpr', TT4.L(['program P;', 'uses', '  UIntr in ''UIntr.pas'',', '  USeen in ''USeen.pas'',',
    '  UUnseen in ''UUnseen.pas'',', '  UEnum in ''UEnum.pas'',',
    '  UOwnEnum in ''UOwnEnum.pas'',', '  UOwnUse in ''UOwnUse.pas'';', 'begin', 'end.']));
  pFx.Put('app\P.dproj', TT4.Dproj('P.dpr', '',
    '<DCCReference Include="UIntr.pas"/><DCCReference Include="USeen.pas"/><DCCReference Include="UUnseen.pas"/>'));
end;

{ The probes of one DB as ';A;B;', in name order. }
function ProbeRows(const pExe, pCwd, pDb: string): string;
begin
  var Names: TArray<string>:= [''];
  for var Line: string in TT4.OutOf(pExe, pCwd, ['sql', '--query', ProbesSql, '--db', pDb]).Split([#13, #10]) do
  begin
    if Line.Trim.StartsWith('Pr') then
    begin
      Names:= Names + [Line.Trim];
    end;
  end;
  Result:= string.Join(';', Names + ['']);
end;

procedure TDLV260DeclaredIfTest.SetupFixture;
begin
  var Fx: TC4Fx:= TC4Fx.Create('v260-declaredif26');
  try
    var Eng: string:= TT4.PrivateEngine(Fx, 'eng');
    var J: string:= Fx.Work.Replace('\', '/');
    PutLibrary(Fx);
    PutProject(Fx);
    TDirectory.CreateDirectory(Fx.P('out'));
    TDirectory.CreateDirectory(Fx.P('local'));
    var LibPath: string:= '{"Search Path":"' + Fx.P('lib').Replace('\', '\\') + '","Browsing Path":""}';
    Fx.Put('bds-registry.json', '{"37.0":{"RootDir":"C:\\NoStudio","Library":{"Win32":' + LibPath + ',"Win64":' + LibPath +
      '},"Environment Variables":{}}}');
    Fx.Put('eng\drag-lint.json', '{ "isolated": true, "settings": { "studio": "37.0", "defaultPlatform": "Win32", "maxJobs": 1 },' +
      ' "indexes": { "outDir": "' + J + '/out", "sections": [' +
      ' { "name": "Library", "db": "library-{platform}.sqlite", "source": "registry-libraries", "platforms": ["Win32"] } ] } }');
    FOldLocal:= GetEnvironmentVariable(LocalEnv);
    FOldReg:= GetEnvironmentVariable(RegEnv);
    SetEnvironmentVariable(LocalEnv, PChar(Fx.P('local')));
    SetEnvironmentVariable(RegEnv, PChar(Fx.P('bds-registry.json')));
    FLog:= TT4.OutOf(Eng, Fx.Work, ['index', '--all', '--jobs', '1']);
    FLog:= FLog + TT4.OutOf(Eng, Fx.Work, ['index', '--project', Fx.P('app\P.dproj'), '--db', Fx.P('out\P.sqlite'),
      '--library-db', Fx.P('out\library-Win32.sqlite')]);
    FRows:= ProbeRows(Eng, Fx.Work, Fx.P('out\P.sqlite'));
    FLibRows:= ProbeRows(Eng, Fx.Work, Fx.P('out\library-Win32.sqlite'));
  finally
    Fx.Free;
  end;
end;

procedure TDLV260DeclaredIfTest.TearDownFixture;
begin
  SetEnvironmentVariable(LocalEnv, if FOldLocal = '' then nil else PChar(FOldLocal));
  SetEnvironmentVariable(RegEnv, if FOldReg = '' then nil else PChar(FOldReg));
end;

procedure TDLV260DeclaredIfTest.Present(const pProbe: string);
begin
  Assert.IsTrue(FRows.Contains(';' + pProbe + ';'), pProbe + ' expected in ' + FRows + ' ' + FLog);
end;

procedure TDLV260DeclaredIfTest.Absent(const pProbe: string);
begin
  Assert.IsFalse(FRows.Contains(';' + pProbe + ';'), pProbe + ' not expected in ' + FRows + ' ' + FLog);
end;

procedure TDLV260DeclaredIfTest.P1_CompilerNamesAreDeclared;
begin
  Present('PrIntrinsic');
  Present('PrAtomic');
  Present('PrSystemDotted');
  Absent('PrBadIntrinsic');
end;

procedure TDLV260DeclaredIfTest.P2_UnseenUnitProvesNothing;
begin
  Present('PrUnseen');
  Present('PrUnseenDotted');
end;

procedure TDLV260DeclaredIfTest.P3_ProvenAbsenceStaysFalse;
begin
  Present('PrAbsent'); // the positive side: the project WAS indexed and the IF not was answered
  Absent('PrBadAbsent');
  Absent('PrBadAbsentDotted');
  Absent('PrBadScopedAbsent');
  Absent('PrBadUnseenOther');
end;

procedure TDLV260DeclaredIfTest.P4_HeldNamesStayDeclared;
begin
  Present('PrScoped');
  Present('PrCase');
  Present('PrOwn');
end;

procedure TDLV260DeclaredIfTest.P6_EnumValuesAreDeclared;
const
  EnumRows = ';PrEnumDotted;PrEnumFirst;PrEnumLast;PrEnumSet;PrEnumValue;';
begin
  Assert.AreEqual(EnumRows + 'PrProc;', FLibRows, 'library walk ' + FLog);
  Assert.IsTrue(FRows.Contains(EnumRows.Replace('PrEnumLast;PrEnumSet;', 'PrEnumLast;PrEnumOwn;')), 'project ' + FRows + ' ' + FLog);
end;

procedure TDLV260DeclaredIfTest.P7_OtherEnumNamesStayAbsent;
begin
  Assert.IsTrue(FLibRows.Contains(';PrProc;'), 'the library walk was indexed ' + FLibRows + FLog);
  Assert.IsFalse(FLibRows.Contains('PrBad'), 'library walk ' + FLibRows);
  Absent('PrBadEnum');
  Absent('PrBadEnumNested');
  Absent('PrBadEnumOwn');
end;

{ The kinds a target's System answers for the names pNames, as '1' (declared) or '0'. }
function SystemAnswers(pTarget: Integer; const pSystemPas: string; const pNames: array of string): string;
begin
  var Profile: TDefineProfile:= Default(TDefineProfile);
  Profile.NumericDefines:= [TPair<string, Integer>.Create('CompilerVersion', pTarget)];
  var Resolver: TPPUnitSourceResolver:= TPPUnitSourceResolver.Create(Profile, nil, nil, nil);
  var Hold: IPPUnitSource:= Resolver;
  Resolver.AddUnitFiles([pSystemPas], nil);
  var Answers: TArray<string>:= nil;
  for var N: string in pNames do
  begin
    var V: TPPValue;
    var Kind: TPPNameKind:= Hold.LookupInUnit('System', N, V);
    Answers:= Answers + [if Kind = pnkDeclared then '1' else '0'];
  end;
  Result:= string.Join('', Answers);
end;

procedure TDLV260DeclaredIfTest.P5_CompilerNamesFollowTheTarget;
begin
  var Fx: TC4Fx:= TC4Fx.Create('v260-declaredif26-target');
  try
    PutLibrary(Fx);
    Assert.AreEqual('1000', SystemAnswers(OldTarget, Fx.P('lib\System.pas'),
      ['PAnsiChar', 'UnicodeString', 'AtomicIncrement', 'DlNotThere']), 'Delphi 7');
    Assert.AreEqual('1110', SystemAnswers(CurrentTarget, Fx.P('lib\System.pas'),
      ['PAnsiChar', 'UnicodeString', 'AtomicIncrement', 'DlNotThere']), 'Delphi 13');
  finally
    Fx.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV260DeclaredIfTest);

end.
