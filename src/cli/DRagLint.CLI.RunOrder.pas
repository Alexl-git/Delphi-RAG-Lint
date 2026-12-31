unit DRagLint.CLI.RunOrder;

{ drag-lint 2.14 -- lane STARTEND314: the verb `run-order start|end`: what a program runs before Application.Run and after it
  returns. Reads the flags, runs DRagLint.Report.RunOrder and writes text, JSON or the two linked pages. }

interface

const
  /// <summary>The verb.</summary>
  RUN_ORDER_VERB = 'run-order';

/// <summary>Runs the verb with the arguments behind it on the command line.</summary>
/// <param name="pArgs">Everything behind `run-order`.</param>
/// <returns>0 = written; 1 = the output file cannot be written; 2 = refused, with the reason on stderr; 3 = unknown flag.</returns>
/// <remarks>Read-only: it opens no index and writes nothing but the file of --output and, for --html, its sister page.</remarks>
function RunRunOrder(const pArgs: TArray<string>): Integer;

/// <summary>Runs the verb with the program's own command line; --help prints its help.</summary>
/// <returns>As RunRunOrder.</returns>
function RunRunOrderVerb: Integer;

implementation

uses
  System.SysUtils, System.StrUtils, System.IOUtils, DRagLint.Report.RunOrder, DRagLint.Report.RunOrder.Units, DRagLint.Report.RunOrder.Text,
  DRagLint.Report.RunOrder.Html, DRagLint.CLI.HelpText, DRagLint.Core.CliError;

const
  EXIT_WRITTEN = 0;
  EXIT_NO_FILE = 1;
  EXIT_REFUSED = 2;
  EXIT_UNKNOWN_FLAG = 3;
  SIDE_NAMES: array [TRunOrderSide] of string = ('start', 'end');

type
  { The flags; the first ones up to rfOutput have a value. }
  TRunOrderFlag = (rfProject, rfPlatform, rfConfig, rfDefine, rfDepth, rfEncoding, rfOutput, rfJson, rfHtml, rfOwn);

  { The command line of one run. }
  TRunOrderArgs = record
    Side: TRunOrderSide;
    HasSide: Boolean;
    Options: TRunOrderOptions;
    AsJson: Boolean;
    AsHtml: Boolean;
    OwnOnly: Boolean;
    OutFile: string;
    BadFlag: string;
    Error: string;
    procedure Take(pFlag: TRunOrderFlag; const pValue: string);
  end;

const
  { every flag of the verb; the docs guard reads this table }
  RUN_ORDER_FLAG_NAMES: array[TRunOrderFlag] of string = ('--project', '--platform', '--config', '--define', '--depth', '--output-encoding', '--output', '--json', '--html', '--own');

procedure TRunOrderArgs.Take(pFlag: TRunOrderFlag; const pValue: string);
begin
  case pFlag of
    rfProject: Options.ProjectFile:= pValue;
    rfConfig: Options.Config:= pValue;
    rfOutput: OutFile:= pValue;
    rfDefine: Options.Defines:= Options.Defines + pValue.Split([';', ','], TStringSplitOptions.ExcludeEmpty);
    rfDepth:
      if not TryStrToInt(pValue, Options.Depth) or (Options.Depth < 1) or (Options.Depth > MAX_CALL_DEPTH) then
        Error:= Format('--depth is a number from 1 to %d', [MAX_CALL_DEPTH]);
    rfEncoding: ; { taken before the verb is called }
    rfJson: AsJson:= True;
    rfHtml: AsHtml:= True;
    rfOwn: OwnOnly:= True;
    rfPlatform:
      begin
        Options.Platform_:= if SameText(pValue, 'win32') then 'Win32' else 'Win64';
        if not MatchText(pValue, ['win32', 'win64']) then Error:= '--platform is win32 or win64';
      end;
  end;
end;

function Refuse(const pWhy: string): Integer;
begin
  Writeln(ErrOutput, 'ERROR: run-order: ' + pWhy);
  Writeln(ErrOutput, '       usage: drag-lint run-order start|end --project <X.dproj|X.dpr> [--platform win32|win64] [--config <name>] ' +
    '[--define A;B] [--depth N] [--own] [--json | --html] [--output <file>]');
  Flush(ErrOutput);
  Result:= EXIT_REFUSED;
end;

function ReadArgs(const pArgs: TArray<string>): TRunOrderArgs;
var
  I: Integer;

  function Value: string;
  begin
    Inc(I);
    Result:= if I <= High(pArgs) then pArgs[I] else '';
  end;

begin
  Result:= Default(TRunOrderArgs);
  I:= 0;
  while I <= High(pArgs) do
  begin
    var Flag: string:= LowerCase(pArgs[I]);
    var Written: string:= pArgs[I];
    var Known: Integer:= IndexStr(Flag, RUN_ORDER_FLAG_NAMES);
    if Known >= 0 then
    begin
      var HasValue: Boolean:= Known <= Ord(rfOutput);
      var Given: string:= if HasValue then Value else '';
      if HasValue and (Given = '') then
      begin
        Result.Error:= Written + ' needs a value';
        Exit;
      end;
      Result.Take(TRunOrderFlag(Known), Given);
    end
    else if ((Flag = 'start') or (Flag = 'end')) and not Result.HasSide then
    begin
      Result.HasSide:= True;
      Result.Side:= if Flag = 'start' then rsStart else rsEnd;
    end
    else if Flag.StartsWith('-') then
    begin
      Result.BadFlag:= Written;
      Exit;
    end
    else
      Result.Error:= 'not understood: ' + Written;
    if Result.Error <> '' then Exit;
    Inc(I);
  end;
  if not Result.HasSide then Result.Error:= 'say start or end'
  else if Result.Options.ProjectFile = '' then Result.Error:= '--project is missing'
  else if not FileExists(Result.Options.ProjectFile) then Result.Error:= 'no such file: ' + Result.Options.ProjectFile
  else if Result.AsJson and Result.AsHtml then Result.Error:= '--json and --html exclude each other'
  else if Result.AsHtml and (Result.OutFile = '') then Result.Error:= '--html needs --output <file.html>';
end;

function WriteFile(const pFile, pText: string): Boolean;
begin
  try
    TFile.WriteAllText(pFile, pText, TUTF8Encoding.Create(False));
    Result:= True;
  except
    on E: Exception do
    begin
      Writeln(ErrOutput, 'ERROR: run-order: ' + E.Message);
      Result:= False;
    end;
  end;
end;

{ Both pages: the one asked for under the given name, the other one beside it. }
function WritePages(const pReport: TRunOrderReport; const pArgs: TRunOrderArgs): Integer;
var
  Other: TRunOrderSide;
begin
  Other:= if pArgs.Side = rsStart then rsEnd else rsStart;
  var OtherFile: string:= ChangeFileExt(pArgs.OutFile, '') + '-' + SIDE_NAMES[Other] + ExtractFileExt(pArgs.OutFile);
  if not WriteFile(pArgs.OutFile, RunOrderHtml(pReport, pArgs.Side, ExtractFileName(OtherFile)))
    or not WriteFile(OtherFile, RunOrderHtml(pReport, Other, ExtractFileName(pArgs.OutFile))) then Exit(EXIT_NO_FILE);
  Writeln(pArgs.OutFile);
  Writeln(OtherFile);
  Result:= EXIT_WRITTEN;
end;

function RunRunOrder(const pArgs: TArray<string>): Integer;
var
  Args: TRunOrderArgs;
  Report: TRunOrderReport;
begin
  Args:= ReadArgs(pArgs);
  if Args.BadFlag <> '' then
  begin
    WriteUnknownOption(Args.BadFlag);
    Exit(EXIT_UNKNOWN_FLAG);
  end;
  if Args.Error <> '' then Exit(Refuse(Args.Error));
  try
    Report:= BuildRunOrder(Args.Options);
  except
    on E: Exception do
    begin
      if (E is not EFileNotFoundException) and (E is not EArgumentException) then raise;
      Exit(Refuse(E.Message));
    end;
  end;
  if Args.AsHtml then Exit(WritePages(Report, Args));
  var Text: string:= if Args.AsJson then RunOrderJson(Report, Args.Side, Args.OwnOnly) else RunOrderText(Report, Args.Side, Args.OwnOnly);
  if Args.OutFile = '' then
  begin
    Writeln(Text);
    Exit(EXIT_WRITTEN);
  end;
  Result:= if WriteFile(Args.OutFile, Text) then EXIT_WRITTEN else EXIT_NO_FILE;
end;

function RunRunOrderVerb: Integer;
var
  Args: TArray<string>;
begin
  Args:= nil;
  for var I: Integer:= 2 to ParamCount do
  begin
    if SameText(ParamStr(I), '--help') or SameText(ParamStr(I), '-h') then
    begin
      WriteVerbHelp(RUN_ORDER_VERB);
      Exit(EXIT_WRITTEN);
    end;
    Args:= Args + [ParamStr(I)];
  end;
  Result:= RunRunOrder(Args);
end;

end.
