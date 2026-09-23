"""Experimental pure translators; no enabled endpoint or verified enum profile.

Native IDs, enum values and inventory metadata must come from a verified
integration profile. These functions never contact a server or debit a wallet.
"""
from copy import deepcopy
from dataclasses import dataclass
import re


class ContractError(ValueError):
    pass


def integer(value, name, low=0, high=0x7fffffff):
    if type(value) is not int or not low <= value <= high:
        raise ContractError(f'{name} must be an integer in [{low}, {high}]')
    return value


@dataclass(frozen=True)
class DrawOption:
    count_type: int
    pulls: int
    step: int

    def __post_init__(self):
        integer(self.count_type, 'count_type', -0x80000000)
        integer(self.step, 'step', high=0xffffffff)
        integer(self.pulls, 'pulls', 1, 11)
        if self.pulls not in (1, 10, 11):
            raise ContractError('The personal backend supports only 1, 10 or 11 pulls')


@dataclass(frozen=True)
class BannerMapping:
    master_lottery_id: int
    backend_banner_id: str
    options: tuple[DrawOption, ...]

    def __post_init__(self):
        integer(self.master_lottery_id, 'master_lottery_id', 1, 0xffffffff)
        if not isinstance(self.backend_banner_id, str) or not 1 <= len(self.backend_banner_id) <= 100:
            raise ContractError('Invalid backend banner ID')
        if not isinstance(self.options, tuple) or not self.options:
            raise ContractError('Explicit immutable draw options are required')
        if any(not isinstance(o, DrawOption) for o in self.options):
            raise ContractError('Invalid draw option')
        keys = [(o.count_type, o.step) for o in self.options]
        if len(keys) != len(set(keys)):
            raise ContractError('Ambiguous count_type/step mapping')


def translate_draw(body, mapping: BannerMapping, request_key: str):
    """Translate a profiled normal draw, preserving its persistent retry key."""
    if type(body) is not dict or set(body) != {'master_lottery_id', 'count_type', 'step', 'numbers'}:
        raise ContractError('Expected exactly the four observed draw fields')
    integer(body['master_lottery_id'], 'master_lottery_id', 1, 0xffffffff)
    integer(body['count_type'], 'count_type', -0x80000000)
    integer(body['step'], 'step', high=0xffffffff)
    if type(body['numbers']) is not list or body['numbers']:
        raise ContractError('Selection numbers require a separate verified adapter')
    if body['master_lottery_id'] != mapping.master_lottery_id:
        raise ContractError('Unknown native banner')
    option = next((o for o in mapping.options if
                   (o.count_type, o.step) == (body['count_type'], body['step'])), None)
    if option is None:
        raise ContractError('Unmapped count_type/step; refusing to guess pull count')
    if not isinstance(request_key, str) or not re.fullmatch(r'[A-Za-z0-9_-]{8,100}', request_key):
        raise ContractError('A persistent client request key is required')
    return {'banner_id': mapping.backend_banner_id, 'count': option.pulls, 'request_key': request_key}


def active_list(entries, function_locks):
    """Validate known inner-response fields, not the complete HTTP contract.

    Native metadata is explicit: no enum IDs, dates or asset paths are invented.
    Unknown metadata is retained for further tracing. Locks are not cleared.
    """
    if type(entries) is not list or type(function_locks) is not list:
        raise ContractError('Entries and function locks must be arrays')
    for value in function_locks:
        integer(value, 'function_lock', high=0xffffffff)
    ids = set()
    for entry in entries:
        if type(entry) is not dict or type(entry.get('info')) is not dict:
            raise ContractError('Each lottery requires nested info')
        info = entry['info']
        ident = integer(info.get('id'), 'info.id', 1, 0xffffffff)
        if ident in ids:
            raise ContractError('Duplicate native banner ID')
        ids.add(ident)
        integer(info.get('type'), 'info.type', -0x80000000)
        for key in ('name', 'description'):
            if not isinstance(info.get(key), str):
                raise ContractError(f'info.{key} must be a string')
        if type(entry.get('price_list')) is not list or not entry['price_list']:
            raise ContractError('An explicit price_list is required')
        for price in entry['price_list']:
            if type(price) is not dict:
                raise ContractError('Each price must be an object')
            for key in ('consume_type', 'count_type', 'price'):
                integer(price.get(key), key, -0x80000000)
            for key in ('consume_master_item_id', 'remain_limit_count', 'bonus_item_id'):
                integer(price.get(key), key, high=0xffffffff)
            if not isinstance(price.get('button_image_path'), str):
                raise ContractError('button_image_path must be explicit')
    return deepcopy({'lottery_list': entries, 'function_lock': function_locks})


def draw_result(items, remain_resource):
    """Validate explicit native metadata; never manufacture owned IDs from UUIDs.

    Validate/render inside the eventual draw transaction and persist the exact
    response before committing the debit. This is only a supported subset:
    positive owned-item IDs, no inferred duplicate conversion or animation enums.
    """
    integer(remain_resource, 'remain_resource')
    if type(items) is not list or not items:
        raise ContractError('Expected a nonempty native result array')
    for item in items:
        if type(item) is not dict:
            raise ContractError('Each result must be an object')
        integer(item.get('master_data_id'), 'master_data_id', 1, 0xffffffff)
        integer(item.get('user_data_id'), 'user_data_id', 1)
        integer(item.get('item_type'), 'item_type', high=0xffffffff)
        for key in ('character_replace_item_id', 'replace_item_amount', 'amount', 'total', 'animation_rarity'):
            integer(item.get(key), key)
        for key in ('is_new', 'is_evolution'):
            if type(item.get(key)) is not bool:
                raise ContractError(f'{key} must be boolean')
    return deepcopy({'data': {'items': items, 'remain_resource': remain_resource}})
