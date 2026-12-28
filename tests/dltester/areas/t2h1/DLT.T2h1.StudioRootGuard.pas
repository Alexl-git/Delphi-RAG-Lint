unit DLT.T2h1.StudioRootGuard;

/// <summary>There is exactly ONE RAD Studio path literal in the engine sources (in DRagLint.Core.StudioEnv.pas), no other unit reads the BDS environment variable or names rsvars.bat, and `selftest studio-root` passes against the shipping engine (precedence and composition).</summary>
/// <remarks>Twin of tests\autotest\run_studio_root_guard.ps1 (7 tests: 5 plus two BDS-classifier controls). The source scan is comment-aware (a state machine over the whole file: // and { } and (* *) comments, doubled quotes inside a literal), as the runner's Get-PascalStringLiterals. The runs happen once, in the fixture set-up; category t2h1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_studio_root_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t2h1')]
  TDLT2h1StudioRootGuardTest = class
  strict private
    FRec: TC4Rec;
    procedure RecordCompiler;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure H1StudioRootGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Generics.Collections,
  System.Math,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Paths;

const
  OWNER_UNIT = 'DRagLint.Core.StudioEnv.pas';
  BDS_LOOKBACK = 40;
  BDS_ENV_CALL = '(GetEnvironmentVariable|GetEnvVar|Environment\w*)\s*\(\s*$';

type
  TLit = record
    Line: Integer;
    Text: string;
    Pre: string;
  end;

function PascalLiterals(const pText: string): TArray<TLit>;
begin
  var Lits: TList<TLit>:= TList<TLit>.Create;
  try
    var I: Integer:= 1;
    var Line: Integer:= 1;
    var N: Integer:= Length(pText);
    var Sb: TStringBuilder:= nil;
    var StartLine: Integer:= 0;
    var PreText: string:= '';
    try
      while I <= N do
      begin
        var C: Char:= pText[I];
        if C = #10 then
        begin
          Inc(Line);
          Inc(I);
        end
        else if Sb <> nil then
        begin
          if C = '''' then
          begin
            if (I < N) and (pText[I + 1] = '''') then
            begin
              Sb.Append('''''');
              Inc(I, 2);
            end
            else
            begin
              var L: TLit;
              L.Line:= StartLine;
              L.Text:= Sb.ToString;
              L.Pre:= PreText;
              Lits.Add(L);
              FreeAndNil(Sb);
              Inc(I);
            end;
          end
          else
          begin
            Sb.Append(C);
            Inc(I);
          end;
        end
        else if C = '''' then
        begin
          Sb:= TStringBuilder.Create;
          StartLine:= Line;
          PreText:= Copy(pText, Max(1, I - BDS_LOOKBACK), Min(BDS_LOOKBACK, I - 1));
          Inc(I);
        end
        else if (C = '/') and (I < N) and (pText[I + 1] = '/') then
        begin
          while (I <= N) and (pText[I] <> #10) do
            Inc(I);
        end
        else if C = '{' then
        begin
          while (I <= N) and (pText[I] <> '}') do
          begin
            if pText[I] = #10 then
              Inc(Line);
            Inc(I);
          end;
          Inc(I);
        end
        else if (C = '(') and (I < N) and (pText[I + 1] = '*') then
        begin
          Inc(I, 2);
          while I < N do
          begin
            if pText[I] = #10 then
              Inc(Line);
            if (pText[I] = '*') and (pText[I + 1] = ')') then
              Break;
            Inc(I);
          end;
          Inc(I, 2);
        end
        else
          Inc(I);
      end;
    finally
      Sb.Free;
    end;
    Result:= Lits.ToArray;
  finally
    Lits.Free;
  end;
end;

{ compile-check against a Studio that only says which compiler was started: bin\dcc64.bat and bin\msbuild.bat write a line, bin64\dcc64.exe is
  some program that writes none. }
procedure TDLT2h1StudioRootGuardTest.RecordCompiler;
const
  SWITCH = 'DCC_PreferredToolArchitecture';
begin
  var Fx: TC4Fx:= TC4Fx.Create('t2hcompiler');
  try
    var Studio: string:= Fx.P('studio');
    var Said: string:= Fx.P('said.txt');
    TDirectory.CreateDirectory(TPath.Combine(Studio, 'bin'));
    TDirectory.CreateDirectory(TPath.Combine(Studio, 'bin64'));
    TFile.WriteAllText(TPath.Combine(Studio, 'bin\rsvars.bat'), '@set PATH=' + Studio + '\bin;%PATH%'#13#10, TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(Studio, 'bin\dcc64.bat'), '@echo bin> "' + Said + '"'#13#10, TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(Studio, 'bin\msbuild.bat'), '@echo arch=%' + SWITCH + '%.> "' + Said + '"'#13#10, TEncoding.ASCII);
    TFile.WriteAllText(Fx.P('uOne.pas'), 'unit uOne;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10, TEncoding.ASCII);
    TFile.WriteAllText(Fx.P('One.dproj'), '<Project/>'#13#10, TEncoding.ASCII);
    var Check: TFunc<string, string>:= function(pTarget: string): string
      begin
        System.SysUtils.DeleteFile(Said);
        Fx.Run(['compile-check', Fx.P(pTarget)]);
        Result:= if TFile.Exists(Said) then Trim(TFile.ReadAllText(Said)) else '';
      end;
    var OldBds: string:= GetEnvironmentVariable('BDS');
    var OldSwitch: string:= GetEnvironmentVariable(SWITCH);
    SetEnvironmentVariable('BDS', PChar(Studio));
    SetEnvironmentVariable(SWITCH, nil);
    try
      var Seen: string:= Check('uOne.pas');
      FRec.Add('no_bin64_unit', Seen = 'bin', 'without a compiler in bin64 the one of bin runs, said: ' + Seen);
      Seen:= Check('One.dproj');
      FRec.Add('no_bin64_project', Seen = 'arch=.', 'without a compiler in bin64 msbuild gets no choice, said: ' + Seen);
      TFile.Copy(TPath.Combine(TPath.Combine(GetEnvironmentVariable('SystemRoot'), 'System32'), 'hostname.exe'), TPath.Combine(Studio, 'bin64\dcc64.exe'));
      Seen:= Check('uOne.pas');
      FRec.Add('bin64_unit', Seen = '', 'the compiler of bin64 runs, not the one of bin, said: ' + Seen);
      Seen:= Check('One.dproj');
      FRec.Add('bin64_project', Seen = 'arch=x64.', 'msbuild is told to take bin64, said: ' + Seen);
      SetEnvironmentVariable(SWITCH, 'x86');
      Seen:= Check('One.dproj');
      FRec.Add('bin64_user_choice', Seen = 'arch=x86.', 'a value of the user stays, said: ' + Seen);
    finally
      SetEnvironmentVariable('BDS', (if OldBds = '' then nil else PChar(OldBds)));
      SetEnvironmentVariable(SWITCH, (if OldSwitch = '' then nil else PChar(OldSwitch)));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT2h1StudioRootGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  RecordCompiler;
  var Fx: TC4Fx:= TC4Fx.Create('t2hstudio');
  try
    var R: TC4Res:= Fx.Run(['selftest', 'studio-root']);
    FRec.Add('selftest', (R.Code = 0) and C4Rx(R.Out, 'STUDIOROOT-OK'), 'exit=' + IntToStr(R.Code) + ', output: ' + R.Out);
  finally
    Fx.Free;
  end;
  var LiteralHits: string:= '';
  var HitCount: Integer:= 0;
  var OwnerOk: Boolean:= False;
  var BdsReaders: string:= '';
  var RsvarsNamers: string:= '';
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('src'), '*.pas', TSearchOption.soAllDirectories) do
  begin
    var Name: string:= TPath.GetFileName(F);
    for var L: TLit in PascalLiterals(TFile.ReadAllText(F)) do
    begin
      if TRegEx.IsMatch(L.Text, '^[A-Z]:\\.*Embarcadero\\Studio\\', [roIgnoreCase]) then
      begin
        Inc(HitCount);
        OwnerOk:= (Name = OWNER_UNIT);
        LiteralHits:= LiteralHits + Name + ':' + IntToStr(L.Line) + ' ';
      end;
      if Name <> OWNER_UNIT then
      begin
        if (L.Text = 'BDS') and TRegEx.IsMatch(L.Pre, BDS_ENV_CALL, [roIgnoreCase]) then
          BdsReaders:= BdsReaders + Name + ':' + IntToStr(L.Line) + ' ';
        if TRegEx.IsMatch(L.Text, 'rsvars\.bat', [roIgnoreCase]) then
          RsvarsNamers:= RsvarsNamers + Name + ':' + IntToStr(L.Line) + ' ';
      end;
    end;
  end;
  FRec.Add('one_literal', HitCount = 1, 'found ' + IntToStr(HitCount) + ' Studio path literals: ' + LiteralHits);
  FRec.Add('owner_unit', (HitCount = 1) and OwnerOk, 'expected the one literal in ' + OWNER_UNIT + ', found ' + LiteralHits);
  FRec.Add('bds_control_env_read', TRegEx.IsMatch('x:= GetEnvironmentVariable(', BDS_ENV_CALL, [roIgnoreCase]), 'classifier missed GetEnvironmentVariable(BDS)');
  FRec.Add('bds_control_label', not TRegEx.IsMatch('Exit(', BDS_ENV_CALL, [roIgnoreCase]), 'classifier flagged a label prefix');
  FRec.Add('no_bds_reader', BdsReaders = '', 'other units read BDS: ' + BdsReaders);
  FRec.Add('no_rsvars_namer', RsvarsNamers = '', 'other units name rsvars.bat: ' + RsvarsNamers);
end;

procedure TDLT2h1StudioRootGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2h1StudioRootGuardTest.H1StudioRootGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('H1StudioRootGuardCheck', ['selftest', 'one_literal', 'owner_unit', 'bds_control_env_read', 'bds_control_label', 'no_bds_reader', 'no_rsvars_namer',
    'no_bin64_unit', 'no_bin64_project', 'bin64_unit', 'bin64_project', 'bin64_user_choice']);
  TDUnitX.RegisterTestFixture(TDLT2h1StudioRootGuardTest);

end.
