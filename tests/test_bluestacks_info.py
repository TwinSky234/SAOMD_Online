import pytest
from tools.bluestacks_info import choose_device, installed_details


def test_requires_explicit_selection_when_multiple_instances_are_running():
    listing = 'List of devices attached\n127.0.0.1:5555\tdevice\n127.0.0.1:5565\tdevice\nother\toffline\n'
    with pytest.raises(ValueError, match='one connected'):
        choose_device(listing)
    assert choose_device(listing, '127.0.0.1:5565') == '127.0.0.1:5565'
    with pytest.raises(ValueError, match='not connected'):
        choose_device(listing, 'other')


def test_package_parser_extracts_abi_without_collecting_unrelated_metadata():
    text = 'userId=12345\nversionCode=555 minSdk=16\nversionName=3.0.2\nprimaryCpuAbi=armeabi-v7a\nsecondaryCpuAbi=null\nsplits=[base, config.armeabi_v7a, InstallTimeAssetPack]\n'
    value = installed_details(text)
    assert value['primary_cpu_abi'] == 'armeabi-v7a'
    assert value['version_code'] == '555'
    assert 'userId' not in value
    assert value['native_library_dir'] is None
