unit DRagLint.LSP.Feature.CodeLens;

{ `textDocument/codeLens` -- one "<n> callers" lens above every routine
  declaration, from the same index counts as draglint/callerCounts
  (ILspServerContext.CallerCounts). The lens runs the client command
  `draglint.showCallers` (answered by workspace/executeCommand, B6) with
  [uri, line]. Registered through the S0 feature registry exactly as
  DRagLint.LSP.Feature.Ping is. }

interface

uses
  System.JSON
  , DRagLint.LSP.Context
  ;

type
  /// <summary>Answers `textDocument/codeLens` with one lens per routine and
  /// advertises codeLensProvider = {resolveProvider: false}.</summary>
  /// <remarks>
  /// Stateless; registered from this unit's initialization. Lenses
  /// are complete as sent (no codeLens/resolve). Lines are 0-based.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.LSP.Feature.CodeLens.initialization (DRagLint.LSP.Feature.CodeLens.pas)</para>
  /// <para>Used in units: DRagLint.LSP.Feature.CodeLens</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLspCodeLensFeature = class(TLspFeature)
  public
    /// <summary>The one method: `textDocument/codeLens`.</summary>
    /// <returns>['textDocument/codeLens'].</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Returns: [CODELENS_METHOD]</para>
    /// <para>Overrides: DRagLint.LSP.Context.TLspFeature.Methods</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.LSP.Feature.CodeLens.TLspCodeLensFeature.AddCapabilities"/>
    /// <seealso cref="DRagLint.LSP.Feature.CodeLens.TLspCodeLensFeature.Handle"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Methods: TArray<string>; override;
    /// <summary>Adds `codeLensProvider: {resolveProvider: false}`.</summary>
    /// <param name="ACaps">initialize.result.capabilities under construction.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: System.JSON.TJSONBool.Create, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0</para>
    /// <para>Overrides: DRagLint.LSP.Context.TLspFeature.AddCapabilities</para>
    /// <para>Directives: override</para>
    /// <seealso cref="System.JSON.TJSONBool.Create"/>
    /// <seealso cref="System.JSON.TJSONObject.AddPair"/>
    /// <seealso cref="System.JSON.TJSONObject.Create"/>
    /// <seealso cref="DRagLint.LSP.Feature.CodeLens.TLspCodeLensFeature.Handle"/>
    /// <seealso cref="DRagLint.LSP.Feature.CodeLens.TLspCodeLensFeature.Methods"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure AddCapabilities(ACaps: TJSONObject); override;
    /// <summary>Replies a CodeLens[]: for each {line, count} of the file's
    /// caller counts, a zero-width range at (line, 0) and the command
    /// `draglint.showCallers` titled '<n> callers' ('1 caller' singular) with
    /// arguments [uri, line]. Above every interface and interface method with at least
    /// one implementor, a second lens titled '<n> implementors' runs
    /// draglint.showImplementors with [uri, line] (1.40). On a routine that raises or handles,
    /// a lens titled 'raises N types, handles M types' (ILspServerContext.ExceptionLenses; ON by
    /// default, off with lsp --no-exception-facts; wave 148 D1) whose command is
    /// draglint.exceptionFacts with [uri, line] (wave 149 LX: the sites, for a quick pick).
    /// A file no store knows answers [].</summary>
    /// <param name="ACtx">The server surface.</param>
    /// <param name="AMethod">Always `textDocument/codeLens`.</param>
    /// <param name="AId">The request id; a notification gets no reply.</param>
    /// <param name="AParams">{textDocument:{uri}}; a missing uri answers [].</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DRagLint.LSP.Context.ILspServerContext.CallerCounts, DRagLint.LSP.Context.ILspServerContext.ExceptionLenses, DRagLint.LSP.Context.ILspServerContext.FileFromUri, DRagLint.LSP.Context.ILspServerContext.ImplementorCounts, DRagLint.LSP.Context.ILspServerContext.Reply, DRagLint.LSP.Feature.CodeLens.BuildLens, DRagLint.LSP.Feature.CodeLens.ImplTitle, DRagLint.LSP.Feature.CodeLens.Title, System.JSON.TJSONArray.AddElement, System.JSON.TJSONArray.Create/0, System.JSON.TJSONArray.GetEnumerator, System.JSON.TJSONArray.TEnumerator.GetCurrent, System.JSON.TJSONArray.TEnumerator.MoveNext, System.JSON.TJSONObject.GetValue, System.JSON.TJSONValue.GetValue/1</para>
    /// <para>Overrides: DRagLint.LSP.Context.TLspFeature.Handle</para>
    /// <para>Catches: Exception (re-raise)</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.CallerCounts"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.ExceptionLenses"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.FileFromUri"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.ImplementorCounts"/>
    /// <seealso cref="DRagLint.LSP.Context.ILspServerContext.Reply"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Handle(const ACtx: ILspServerContext; const AMethod: string; const AId: TJSONValue; const AParams: TJSONObject); override;
  end;

implementation

uses
  System.SysUtils
  ;

const
  CODELENS_METHOD  = 'textDocument/codeLens';
  CODELENS_COMMAND = 'draglint.showCallers';
  IMPL_COMMAND     = 'draglint.showImplementors';
  { Wave 149 LX (spec P1): a click on an exception lens asks the server for its sites
    (workspace/executeCommand, arguments [uri, line]); VS Code shows them in a quick pick. }
  EXC_COMMAND      = 'draglint.exceptionFacts';

function Position(ALine0: Integer): TJSONObject;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('line'     , TJSONNumber.Create(ALine0));
  Result.AddPair('character', TJSONNumber.Create(0));
end;

{ `0 callers, 3 possible, 1 form event`, in the words of the RAD Studio note }
function Title(AEntry: TJSONObject): string;
begin
  var Count: Integer:= AEntry.GetValue<Integer>('count');
  Result:= Count.ToString + (if Count = 1 then ' caller' else ' callers');
  var Possible: Integer:= AEntry.GetValue<Integer>('possible', 0);
  if Possible > 0 then Result:= Result + Format(', %d possible', [Possible]);
  var Events: Integer:= AEntry.GetValue<Integer>('events', 0);
  if Events > 0 then Result:= Result + (if Events = 1 then ', 1 form event' else Format(', %d form events', [Events]));
end;

function ImplTitle(ACount: Integer): string;
begin
  Result:= ACount.ToString + (if ACount = 1 then ' implementor' else ' implementors');
end;

function BuildLens(const AUri: string; ALine0: Integer; const ATitle, ACommand: string): TJSONObject;
begin
  Result:= TJSONObject.Create;
  try
    var Rng: TJSONObject:= TJSONObject.Create;
    Result.AddPair('range', Rng);
    Rng.AddPair('start', Position(ALine0));
    Rng.AddPair('end'  , Position(ALine0));
    var Cmd: TJSONObject:= TJSONObject.Create;
    Result.AddPair('command', Cmd);
    Cmd.AddPair('title'  , ATitle);
    Cmd.AddPair('command', ACommand);
    var Args: TJSONArray:= TJSONArray.Create;
    Cmd.AddPair('arguments', Args);
    Args.Add(AUri);
    Args.Add(ALine0);
  except
    on Exception do
    begin
      Result.Free;
      raise;
    end;
  end;
end;

class function TLspCodeLensFeature.Methods: TArray<string>;
begin
  Result:= [CODELENS_METHOD];
end;

class procedure TLspCodeLensFeature.AddCapabilities(ACaps: TJSONObject);
begin
  var Lens: TJSONObject:= TJSONObject.Create;
  Lens.AddPair('resolveProvider', TJSONBool.Create(False));
  ACaps.AddPair('codeLensProvider', Lens);
end;

procedure TLspCodeLensFeature.Handle(const ACtx: ILspServerContext; const AMethod: string; const AId: TJSONValue; const AParams: TJSONObject);
begin
  if AId = nil then Exit;
  var Res: TJSONArray:= TJSONArray.Create;
  try
    var Uri: string:= '';
    var Doc: TJSONObject:= nil;
    if AParams <> nil then Doc:= AParams.GetValue('textDocument') as TJSONObject;
    if (Doc <> nil) and (Doc.GetValue('uri') <> nil) then Uri:= Doc.GetValue('uri').Value;
    var Path: string:= '';
    if Uri <> '' then Path:= ACtx.FileFromUri(Uri);
    if Path <> '' then
    begin
      var Counts: TJSONArray:= ACtx.CallerCounts(Path);
      try
        for var E: TJSONValue in Counts do
          Res.AddElement(BuildLens(Uri, (E as TJSONObject).GetValue<Integer>('line'), Title(E as TJSONObject), CODELENS_COMMAND));
      finally
        Counts.Free;
      end;
      var Impls: TJSONArray:= ACtx.ImplementorCounts(Path);
      try
        for var E: TJSONValue in Impls do
          Res.AddElement(BuildLens(Uri, (E as TJSONObject).GetValue<Integer>('line'), ImplTitle((E as TJSONObject).GetValue<Integer>('count')), IMPL_COMMAND));
      finally
        Impls.Free;
      end;
      var Excs: TJSONArray:= ACtx.ExceptionLenses(Path); { D1 (wave 148): 'raises N types, handles M types' }
      try
        for var E: TJSONValue in Excs do
          Res.AddElement(BuildLens(Uri, (E as TJSONObject).GetValue<Integer>('line'), (E as TJSONObject).GetValue<string>('title'), EXC_COMMAND));
      finally
        Excs.Free;
      end;
    end;
  except
    on Exception do
    begin
      Res.Free;
      raise;
    end;
  end;
  ACtx.Reply(AId, Res);
end;

initialization
  RegisterLspFeature(TLspCodeLensFeature);

end.
