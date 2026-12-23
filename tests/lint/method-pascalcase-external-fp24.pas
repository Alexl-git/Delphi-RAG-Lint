unit mpcext24;
interface
type
  IFoo = interface
    function _AddRef: Integer; stdcall;
  end;
function ts_parser_new: Pointer; cdecl; external 'tree-sitter.dll';
function ts_parser_old: Pointer; cdecl; external 'tree-sitter.dll' name 'ts_parser_old';
procedure do_work;
implementation
procedure do_work;
begin
end;
procedure ts_impl_ext; cdecl; external 'x.dll';
end.
