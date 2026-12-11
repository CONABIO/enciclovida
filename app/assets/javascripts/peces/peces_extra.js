var limpiaBusqueda = function(){
	var controles = ".porGrupo input, .porSemaforo input, .porSustentable input, .porZonas input, .porNombreGrupo input, .porNombreGrupo select, .porCriterios input, .porCriterios select";
	var visuales = ".porGrupo span, .porSemaforo span, .porSustentable span, .porZonas span, .porZonas path, .porCriterios span";
	var inputsALimpiar = $(controles + ", " + visuales);
	inputsALimpiar.attr("disabled", false).removeClass("disabled zona-seleccionada").prop("checked", false);
	$("#id, #nombre, .porNombreGrupo input, .porNombreGrupo select").val('');
	$('#edo_cons').selectpicker('val','');
};

var bloqueaBusqueda = function(){
	var controles = ".porGrupo input, .porSemaforo input, .porSustentable input, .porZonas input, .porNombreGrupo select, .porCriterios input, .porCriterios select";
	var visuales = ".porGrupo span, .porSemaforo span, .porSustentable span, .porZonas span, .porZonas path, .porCriterios span";
	var inputsABloquear = $(controles + ", " + visuales);
	inputsABloquear.attr("disabled", true).addClass("disabled").prop("checked", false);
};

var asignaFiltros = function(params)
{
	if (params.edo_cons != undefined) $('#edo_cons').selectpicker('val',params.edo_cons);
};

$(document).ready(function(){

        $(document).on('click', '.cerrar-popover-pez', function(event){
                event.preventDefault();
                $('[data-toggle="popover"]').popover('hide');
        });

	TYPES = ['peces'];
	soulmateAsigna('peces');
	
	$('[data-toggle="popover"]').one('click', function(){
		var button = $(this);
		var idEspecie = $(button).data('especie-id');
		var pestaña = '/pmc/peces/'+idEspecie+'?mini=true';
		$('[data-toggle="popover"]').popover('hide');
		jQuery.get(pestaña).done(function(data){
			button.popover({
				html:true,
				sanitize:true,
                                whiteList: {
                                    '*': ['class', 'id', 'title', 'aria-hidden', 'aria-label', 'tooltip-title'],
                                    a: ['href', 'target', 'rel'],
                                    button: ['type'],
                                    div: [],
                                    span: [],
                                    p: [],
                                    h5: [],
                                    h6: [],
                                    strong: [],
                                    b: [],
                                    i: [],
                                    em: [],
                                    small: [],
                                    br: [],
                                    hr: [],
                                    ul: [],
                                    li: [],
                                    table: [],
                                    thead: [],
                                    tbody: [],
                                    tr: [],
                                    th: ['colspan', 'rowspan'],
                                    td: ['colspan', 'rowspan']
                                },
				container: 'body',
				placement: function(){
					if($(window).width() < 990){
						return 'bottom'
					}else{
						if(($(window).width() - button.offset().left) < $(window).width()/2){
							return 'left';
						}else{
							return 'right';
						}
					}
				},
				trigger: 'manual',
				content: data,
			}).popover('show');

			button.off('click.pezPopover').on('click.pezPopover', function(){
			    $('[data-toggle="popover"]').not(this).popover('hide');
			    $(this).popover('show');
			});
		});
	});
	
	$("path[id^=path_zonas_]").on('click', function(){
		$(this).toggleClass('zona-seleccionada');
		var input = $('#' + this.id.replace('path_',''));
		input.prop("checked", !input.prop("checked"));
	});
	
	
	$(".porZonas input").each(function(index, item){
		if($(item).prop('checked')){
			$('#path_' + item.id).addClass('zona-seleccionada');
		}
	});
	
	$("html,body").animate({scrollTop: 105}, 500);
	
	if($('#id').val()!=''){bloqueaBusqueda();}
	
});

var scroll_array = false;

/*var scrollToAnchor = function(){
    if(scroll_array){
        $('#porCriterios').css('display', 'none');
        $("html,body").animate({scrollTop: $('#busqueda_avanzada').offset().top},'slow');
        scroll_array =  false;
    }else{
        $('#porCriterios').css('display', 'block');
        $('html,body').animate({scrollTop: $('#scroll_down_up').offset().top},'slow');
        scroll_array = true;
    }
    $('#scroll_down_up span').toggleClass("glyphicon-menu-down glyphicon-menu-up");
};*/