unit uComment;

{ comment-names-missing-member: a line marked HIT carries the finding, every other line none. }

interface

uses
  System.Classes;

type
  TBaseStore = class
  public
    procedure Open;
  end;

  TStore = class(TBaseStore)
  public
    type
      TRow = record
        Name: string;
      end;
  public
    procedure Post;
    function GetName: string;
  end;

  { A helper adds a member. }
  TStoreHelper = class helper for TStore
  public
    procedure Export;
  end;

  { The library has a class of this name, with Refresh. }
  TPanel = class
  public
    procedure Draw;
  end;

  { The ancestor is in no index: nobody knows what it declares. }
  TOpen = class(TSomewhereElse)
  end;

implementation

{ TStore.Save has to run first. }  // HIT
procedure TBaseStore.Open;
begin
end;

// Calls TStore.Save and waits for TStore.Post.  // HIT
procedure TStore.Post;
begin
end;

(* The name comes from uComment.TStore.LoadName,   // HIT
   it is kept until the store is closed. *)
function TStore.GetName: string;
begin
  // see TStore.TRow.Caption  // HIT
  Result:= '';
end;

{ Right: TStore.Post, TStore.Open of the ancestor, TStore.Export of the helper, TStore.Create and TStore.TRow.Name. }
{ A family of names: TStore.Get*, TStore.LoadXxx, TStore.Method. The interface TStore.IDispatch. }
{ Files: TStore.pas, C:\Work\TStore.Data and TStore.txt. }
{ The library has this one: TPanel.Refresh. TOpen.Anything is not known. TMissing.Run is no class here. }
{ It was TStore.Load before. TStore.Load was removed in version 2. }
{ TStore.Load was
  renamed. }
{ - Added TStore.Undo. }
// TStore.Undo(1);
//procedure TStore.Undo(const AName,
//  ATitle: string);
procedure TStoreHelper.Export;
begin
end;

/// <summary>The other rule reads this one: <see cref="TStore.Undo"/>.</summary>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: TStore.Undo</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure TPanel.Draw;
begin
end;

end.
